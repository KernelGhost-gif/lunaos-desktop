#!/bin/bash -eu

cd "$SRC/lunaos-desktop"

$CXX $CXXFLAGS -std=c++20 \
  -Ishell/src/common \
  shell/fuzz/desktop_entry_fuzzer.cpp \
  -o "$OUT/desktop_entry_fuzzer" \
  $LIB_FUZZING_ENGINE

cp shell/fuzz/desktop_entry_fuzzer.dict "$OUT/desktop_entry_fuzzer.dict"
zip -q -r "$OUT/desktop_entry_fuzzer_seed_corpus.zip" \
  shell/fuzz/corpus/desktop_entry
