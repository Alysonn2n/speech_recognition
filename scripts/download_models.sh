#!/usr/bin/env bash
set -euo pipefail

BASE=https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models
DEST="$(cd "$(dirname "$0")/.." && pwd)/assets/models"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

mkdir -p "$DEST"
curl -fSL "$BASE/silero_vad.onnx" -o "$DEST/silero_vad.onnx"
curl -fSL "$BASE/sherpa-onnx-whisper-tiny.tar.bz2" -o "$TMP/whisper.tar.bz2"
tar xjf "$TMP/whisper.tar.bz2" -C "$TMP"
cp "$TMP"/sherpa-onnx-whisper-tiny/tiny-{encoder.int8.onnx,decoder.int8.onnx,tokens.txt} "$DEST/"
ls -la "$DEST"
