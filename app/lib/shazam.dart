// Clean-room Dart implementation of the Shazam acoustic signature format and
// peak-picking algorithm, following the parameters and wire structure
// documented by shazamio-core v2.1.0 (MIT License, Copyright (c) 2024 dotX12).

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

const _sampleRateHz = 16000;
const _frameLength = 2048;
const _hopLength = 128;
const _binCount = _frameLength ~/ 2 + 1; // 1025
const _historyLength = 256;

const _peakLag = 45;
const _referenceLag = 48;
const _frequencyNeighbourDistances = [2, 3, 6, 9];
const _timeNeighbourDistances = [4, 7, 14, 21, 28, 35, 42];
const _spreadBackLags = [1, 3, 6];

const _firstPeakBin = 10;
const _lastPeakBin = 1014;
const _minPeakPower = 1.0 / 64.0;
const _minSpectrumPower = 1e-10;
const _refinedBinHzNumerator = 125;
const _refinedBinHzDenominator = 1024;

const _dataUriPrefix = 'data:audio/vnd.shazam.sig;base64,';
const _headerLength = 48;
const _headerMagic = 0xcafe2580;
const _headerSecondMagic = 0x94119c00;
const _headerFixedValue = 0x007c0000;
const _sampleRateIdShift = 27;
const _sampleRateId16k = 3;
const _bodyMagic = 0x40000000;
const _bandMarkerBase = 0x60030040;
const _frameEscape = 0xff;

final Float64List _hannWindow = _buildHannWindow();

Float64List _buildHannWindow() {
  const period = _frameLength + 1;
  final window = Float64List(_frameLength);
  for (int i = 0; i < _frameLength; i++) {
    final s = math.sin(math.pi * (i + 1) / period);
    window[i] = s * s;
  }
  return window;
}

final List<int> _crc32Table = () {
  final table = List<int>.filled(256, 0);
  for (int i = 0; i < 256; i++) {
    int c = i;
    for (int bit = 0; bit < 8; bit++) {
      c = (c & 1) != 0 ? (0xedb88320 ^ (c >>> 1)) : (c >>> 1);
    }
    table[i] = c;
  }
  return table;
}();

int _crc32(Uint8List bytes, int start) {
  int crc = 0xffffffff;
  for (int i = start; i < bytes.length; i++) {
    crc = _crc32Table[(crc ^ bytes[i]) & 0xff] ^ (crc >>> 8);
  }
  return (crc ^ 0xffffffff) & 0xffffffff;
}

enum _FrequencyBand {
  hz250To520,
  hz520To1450,
  hz1450To3500,
  hz3500To5500;

  static _FrequencyBand? containing(int frequencyHz) {
    if (frequencyHz >= 250 && frequencyHz <= 519) return hz250To520;
    if (frequencyHz >= 520 && frequencyHz <= 1449) return hz520To1450;
    if (frequencyHz >= 1450 && frequencyHz <= 3499) return hz1450To3500;
    if (frequencyHz >= 3500 && frequencyHz <= 5500) return hz3500To5500;
    return null;
  }
}

class _FrequencyPeak {
  const _FrequencyPeak(this.frame, this.magnitude, this.refinedBin);
  final int frame;
  final int magnitude;
  final int refinedBin;
}

class _Frame {
  _Frame() : power = Float64List(_binCount), spread = Float64List(_binCount);
  final Float64List power;
  final Float64List spread;
}

class _Spectrogram {
  final Int16List _samples = Int16List(_frameLength);
  final List<_Frame> _history = List.generate(_historyLength, (_) => _Frame());
  int _historyCount = 0;
  final Map<_FrequencyBand, List<_FrequencyPeak>> peaksByBand = {};

  final Float64List _fftRe = Float64List(_frameLength);
  final Float64List _fftIm = Float64List(_frameLength);

  int _slot(int lag) => (_historyCount + _historyLength - 1 - lag) % _historyLength;

  _Frame _ago(int lag) => _history[_slot(lag)];

  void pushHop(Int16List pcm, int offset) {
    for (int i = 0; i < _frameLength - _hopLength; i++) {
      _samples[i] = _samples[i + _hopLength];
    }
    for (int i = 0; i < _hopLength; i++) {
      _samples[_frameLength - _hopLength + i] = pcm[offset + i];
    }

    final slotFrame = _history[_historyCount % _historyLength];
    _computePowerSpectrum(slotFrame.power);

    final power = slotFrame.power;
    final spread = slotFrame.spread;
    spread.setAll(0, power);
    for (int bin = 0; bin < _binCount - 2; bin++) {
      final m = math.max(power[bin], math.max(power[bin + 1], power[bin + 2]));
      spread[bin] = m;
    }

    _historyCount++;

    for (final lag in _spreadBackLags) {
      final earlierSpread = _ago(lag).spread;
      for (int i = 0; i < _binCount; i++) {
        if (spread[i] > earlierSpread[i]) {
          earlierSpread[i] = spread[i];
        }
      }
    }

    if (_historyCount > _peakLag) {
      _pickPeaks();
    }
  }

  void _computePowerSpectrum(Float64List outPower) {
    for (int i = 0; i < _frameLength; i++) {
      _fftRe[i] = _samples[i].toDouble() * _hannWindow[i];
      _fftIm[i] = 0.0;
    }

    // Iterative radix-2 Cooley-Tukey FFT.
    int j = 0;
    for (int i = 1; i < _frameLength; i++) {
      int bit = _frameLength >> 1;
      while ((j & bit) != 0) {
        j ^= bit;
        bit >>= 1;
      }
      j ^= bit;
      if (i < j) {
        final tr = _fftRe[i];
        _fftRe[i] = _fftRe[j];
        _fftRe[j] = tr;
      }
    }

    for (int len = 2; len <= _frameLength; len <<= 1) {
      final halfLen = len >> 1;
      final angle = -math.pi / halfLen;
      final wStepRe = math.cos(angle);
      final wStepIm = math.sin(angle);
      for (int start = 0; start < _frameLength; start += len) {
        double wRe = 1.0;
        double wIm = 0.0;
        for (int k = 0; k < halfLen; k++) {
          final even = start + k;
          final odd = even + halfLen;
          final oddRe = _fftRe[odd] * wRe - _fftIm[odd] * wIm;
          final oddIm = _fftRe[odd] * wIm + _fftIm[odd] * wRe;
          _fftRe[odd] = _fftRe[even] - oddRe;
          _fftIm[odd] = _fftIm[even] - oddIm;
          _fftRe[even] = _fftRe[even] + oddRe;
          _fftIm[even] = _fftIm[even] + oddIm;
          final nextWRe = wRe * wStepRe - wIm * wStepIm;
          wIm = wRe * wStepIm + wIm * wStepRe;
          wRe = nextWRe;
        }
      }
    }

    const scaleFactor = 1.0 / 131072.0;
    for (int bin = 0; bin < _binCount; bin++) {
      final re = _fftRe[bin];
      final im = _fftIm[bin];
      final mag = (re * re + im * im) * scaleFactor;
      outPower[bin] = mag < _minSpectrumPower ? _minSpectrumPower : mag;
    }
  }

  void _pickPeaks() {
    final frameIndex = _historyCount - 1 - _peakLag;
    final candidate = _ago(_peakLag).power;
    final reference = _ago(_referenceLag).spread;

    final timeNeighbours = <Float64List>[
      for (final distance in _timeNeighbourDistances) ...[
        _ago(_referenceLag - distance).spread,
        _ago(_referenceLag + distance).spread,
      ],
    ];

    for (int bin = _firstPeakBin; bin <= _lastPeakBin; bin++) {
      final power = candidate[bin];
      final below = bin - 1;
      if (power < _minPeakPower || power < reference[below]) continue;

      bool beatsFreq = true;
      for (final distance in _frequencyNeighbourDistances) {
        if (power <= reference[below - distance] ||
            power <= reference[below + distance]) {
          beatsFreq = false;
          break;
        }
      }
      if (!beatsFreq) continue;

      bool beatsTime = true;
      for (final frame in timeNeighbours) {
        if (power <= frame[below]) {
          beatsTime = false;
          break;
        }
      }
      if (!beatsTime) continue;

      final magnitude = _logMagnitude(power);
      final refinedBin = _refineBin(
        bin,
        _logMagnitude(candidate[bin - 1]),
        magnitude,
        _logMagnitude(candidate[bin + 1]),
      );
      final frequencyHz =
          refinedBin * _refinedBinHzNumerator ~/ _refinedBinHzDenominator;
      final band = _FrequencyBand.containing(frequencyHz);
      if (band == null) continue;

      peaksByBand.putIfAbsent(band, () => []).add(
        _FrequencyPeak(
          frameIndex,
          magnitude.toInt().clamp(0, 0xffff),
          refinedBin,
        ),
      );
    }
  }

  static double _logMagnitude(double power) =>
      math.max(_minPeakPower, math.log(power)) * 1477.3 + 6144.0;

  static int _refineBin(int bin, double below, double peak, double above) {
    final curvature = peak * 2.0 - below - above;
    if (curvature.abs() < 1e-12) return bin * 64;
    final offset = (above - below) * 32.0 / curvature;
    return (bin * 64 + offset.toInt()).clamp(0, 0xffff);
  }
}

Uint8List _encodeFingerprint(
  int sampleCount,
  Map<_FrequencyBand, List<_FrequencyPeak>> peaksByBand,
) {
  final bands = peaksByBand.keys.toList()..sort((a, b) => a.index.compareTo(b.index));
  final body = BytesBuilder(copy: false);

  for (final band in bands) {
    final peaks = peaksByBand[band]!;
    if (peaks.isEmpty) continue;
    final encodedPeaks = BytesBuilder(copy: false);
    int prevFrame = 0;

    for (final peak in peaks) {
      int delta = peak.frame - prevFrame;
      if (delta >= _frameEscape) {
        encodedPeaks.addByte(_frameEscape);
        _writeUint32LE(encodedPeaks, peak.frame);
        delta = 0;
      }
      encodedPeaks.addByte(delta);
      _writeUint16LE(encodedPeaks, peak.magnitude);
      _writeUint16LE(encodedPeaks, peak.refinedBin);
      prevFrame = peak.frame;
    }

    final peakBytes = encodedPeaks.takeBytes();
    _writeUint32LE(body, _bandMarkerBase + band.index);
    _writeUint32LE(body, peakBytes.length);
    body.add(peakBytes);
    final pad = (4 - peakBytes.length % 4) % 4;
    for (int i = 0; i < pad; i++) {
      body.addByte(0);
    }
  }

  final bodyBytes = body.takeBytes();
  final bodyLength = bodyBytes.length + 8;
  final paddedSampleCount = sampleCount + _sampleRateHz * 24 ~/ 100;

  final signature = Uint8List(_headerLength + bodyLength);
  final headerView = ByteData.sublistView(signature);
  final words = [
    _headerMagic,
    0,
    bodyLength,
    _headerSecondMagic,
    0,
    0,
    0,
    _sampleRateId16k << _sampleRateIdShift,
    0,
    0,
    paddedSampleCount,
    _headerFixedValue,
    _bodyMagic,
    bodyLength,
  ];
  for (int i = 0; i < words.length; i++) {
    headerView.setUint32(i * 4, words[i], Endian.little);
  }
  signature.setRange(_headerLength + 8, signature.length, bodyBytes);

  final checksum = _crc32(signature, 8);
  headerView.setUint32(4, checksum, Endian.little);
  return signature;
}

void _writeUint32LE(BytesBuilder out, int value) {
  out.addByte(value & 0xff);
  out.addByte((value >> 8) & 0xff);
  out.addByte((value >> 16) & 0xff);
  out.addByte((value >> 24) & 0xff);
}

void _writeUint16LE(BytesBuilder out, int value) {
  out.addByte(value & 0xff);
  out.addByte((value >> 8) & 0xff);
}

/// Resamples 8 kHz 16-bit little-endian mono PCM to 16 kHz via linear interpolation.
Uint8List resample8kTo16k(Uint8List input8k) {
  final inputSamples = input8k.length ~/ 2;
  final inData = ByteData.sublistView(input8k);
  final outputBytes = Uint8List(inputSamples * 4);
  final outData = ByteData.sublistView(outputBytes);

  for (int i = 0; i < inputSamples; i++) {
    final s1 = inData.getInt16(i * 2, Endian.little);
    final s2 =
        (i + 1 < inputSamples) ? inData.getInt16((i + 1) * 2, Endian.little) : s1;
    outData.setInt16(i * 4, s1, Endian.little);
    outData.setInt16(
      i * 4 + 2,
      ((s1 + s2) ~/ 2).clamp(-32768, 32767),
      Endian.little,
    );
  }
  return outputBytes;
}

/// Generates a Shazam signature Data URI (`data:audio/vnd.shazam.sig;base64,...`)
/// from 8 kHz 16-bit little-endian mono PCM bytes.
String generateShazamSignature(Uint8List pcm8k) {
  final pcm16kBytes = resample8kTo16k(pcm8k);
  if (pcm16kBytes.length < 2 || pcm16kBytes.length % 2 != 0) {
    throw ArgumentError('samples must be 16-bit PCM');
  }
  final view = ByteData.sublistView(pcm16kBytes);
  final sampleCount = pcm16kBytes.length ~/ 2;
  final samples = Int16List(sampleCount);
  for (int i = 0; i < sampleCount; i++) {
    samples[i] = view.getInt16(i * 2, Endian.little);
  }

  final spectrogram = _Spectrogram();
  for (int offset = 0; offset + _hopLength <= sampleCount; offset += _hopLength) {
    spectrogram.pushHop(samples, offset);
  }

  final encoded = _encodeFingerprint(sampleCount, spectrogram.peaksByBand);
  return '$_dataUriPrefix${base64Encode(encoded)}';
}

String generateUuidV4() {
  final random = math.Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}
