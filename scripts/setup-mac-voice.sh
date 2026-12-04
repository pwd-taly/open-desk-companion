#!/bin/bash
set -euo pipefail

readonly WHISPER_TAG=b4938
readonly WHISPER_COMMIT=371b5a7561823ab2bb32142d2751e35e7534727b
readonly MODEL_REVISION=f281eb45af861ab5e5297d23694b7d46e090c02c
readonly MODEL_SHA256=4baf70dd0d7c4247ba2b81fafd9c01005ac77c2f9ef064e00dcf195d0e2fdd2f
readonly MODEL_NAME=ggml-base.en-q5_1.bin
readonly MODEL_LICENSE_URL=https://raw.githubusercontent.com/openai/whisper/v20240930/LICENSE
readonly MODEL_LICENSE_SHA256=b5d65a59060e68c4ff940e1eddfa6f94b2d68fdf58ed7f4dd57721c997e35e9d

usage() {
  printf 'Usage: %s [--source-dir PATH] [--model-file PATH] [--model-license PATH]\n' "$0"
}

source_dir=
model_file=
model_license=
while [[ $# -gt 0 ]]; do
  case "$1" in
    --source-dir|--model-file|--model-license)
      if [[ $# -lt 2 ]]; then usage >&2; exit 2; fi
      case "$1" in
        --source-dir) source_dir=$2 ;;
        --model-file) model_file=$2 ;;
        --model-license) model_license=$2 ;;
      esac
      shift 2
      ;;
    -h|--help) usage; exit 0 ;;
    *) usage >&2; exit 2 ;;
  esac
done

if [[ "$(uname -s)" != Darwin || "$(uname -m)" != arm64 ]]; then
  printf 'Run this script on an Apple Silicon Mac with a native shell.\n' >&2
  exit 1
fi

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
scratch="$(mktemp -d "${TMPDIR:-/tmp}/open-desk-whisper.XXXXXXXX")"
trap 'rm -rf -- "$scratch"' EXIT

if [[ -z "$source_dir" ]]; then
  git clone --depth 1 --branch "$WHISPER_TAG" --no-checkout \
    https://github.com/ggml-org/whisper.cpp.git "$scratch/source"
else
  # Clone only committed files from the staged checkout.
  git clone --quiet --no-local --no-checkout -- "$source_dir" "$scratch/source"
fi
if [[ "$(git -C "$scratch/source" rev-parse --verify HEAD)" != "$WHISPER_COMMIT" ]]; then
  printf 'Whisper source must be %s (%s).\n' "$WHISPER_TAG" "$WHISPER_COMMIT" >&2
  exit 1
fi
git -C "$scratch/source" checkout --quiet --detach "$WHISPER_COMMIT"

if [[ -n "$model_file" ]]; then
  cp -- "$model_file" "$scratch/$MODEL_NAME"
else
  curl --proto '=https' --fail --location --retry 3 \
    --output "$scratch/$MODEL_NAME" \
    "https://huggingface.co/ggerganov/whisper.cpp/resolve/$MODEL_REVISION/$MODEL_NAME"
fi
(cd "$scratch" && printf '%s  %s\n' "$MODEL_SHA256" "$MODEL_NAME" | shasum -a 256 -c -)

if [[ -n "$model_license" ]]; then
  cp -- "$model_license" "$scratch/model.LICENSE"
else
  curl --proto '=https' --fail --location --retry 3 --output "$scratch/model.LICENSE" "$MODEL_LICENSE_URL"
fi
(cd "$scratch" && printf '%s  model.LICENSE\n' "$MODEL_LICENSE_SHA256" | shasum -a 256 -c -)

# The optional BLAS backend references macOS 13.3 symbols on current SDKs.
cmake -S "$scratch/source" -B "$scratch/build" \
  -DCMAKE_BUILD_TYPE=Release -DCMAKE_OSX_ARCHITECTURES=arm64 -DCMAKE_OSX_DEPLOYMENT_TARGET=12.0 \
  -DBUILD_SHARED_LIBS=OFF -DGGML_METAL=OFF -DGGML_NATIVE=OFF \
  -DGGML_CCACHE=OFF -DGGML_BLAS=OFF -DGGML_OPENMP=OFF \
  -DWHISPER_SDL2=OFF -DWHISPER_BUILD_TESTS=OFF -DWHISPER_BUILD_EXAMPLES=ON
cmake --build "$scratch/build" --config Release --parallel 5 --target whisper-cli whisper-server

for name in whisper-cli whisper-server; do
  binary="$scratch/build/bin/$name"
  if [[ "$(lipo -archs "$binary")" != arm64 ]]; then
    printf '%s is not arm64.\n' "$name" >&2
    exit 1
  fi
  if ! otool -L "$binary" | awk 'NR > 1 && $1 !~ /^\/(usr\/lib|System\/Library)\// {print; status=1} END {exit status}'; then
    printf '%s links against a library outside the macOS system paths.\n' "$name" >&2
    exit 1
  fi
  codesign --force --sign - "$binary"
  codesign --verify --strict "$binary"
done

"$scratch/build/bin/whisper-cli" -m "$scratch/$MODEL_NAME" \
  -f "$scratch/source/samples/jfk.wav" -nt > "$scratch/transcript.txt" 2> "$scratch/transcribe.log"
if ! grep -qi 'ask not what your country can do for you' "$scratch/transcript.txt"; then
  printf 'Whisper did not produce the expected sample transcription.\n' >&2
  cat "$scratch/transcribe.log" >&2
  exit 1
fi

mkdir -p "$root/vendor/whisper-mac" "$root/vendor/whisper-models"
install -m 755 "$scratch/build/bin/whisper-cli" "$scratch/build/bin/whisper-server" "$root/vendor/whisper-mac/"
install -m 644 "$scratch/source/LICENSE" "$root/vendor/whisper-mac/LICENSE"
install -m 644 "$scratch/$MODEL_NAME" "$root/vendor/whisper-models/$MODEL_NAME"
install -m 644 "$scratch/model.LICENSE" "$root/vendor/whisper-models/LICENSE"
printf 'Apple Silicon Whisper binaries and verified English model are ready.\n'
