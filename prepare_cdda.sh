#!/usr/bin/env bash

set -e

OUTDIR="graveble"
TRACKLIST="$1"

mkdir -p "$OUTDIR"

i=1

for f in *.wav; do

    echo "Processing: $f"

    samples=$(soxi -s "$f")
    rate=$(soxi -r "$f")
    bits=$(soxi -b "$f")
    channels=$(soxi -c "$f")

    tmp="$OUTDIR/tmp.wav"

    # conversion si nécessaire
    if [[ "$rate" != "44100" || "$bits" != "16" || "$channels" != "2" ]]; then
        echo "  converting to 44100Hz 16bit stereo"
        sox "$f" -r 44100 -b 16 -c 2 "$tmp"
    else
        cp "$f" "$tmp"
    fi

    samples=$(soxi -s "$tmp")

    r=$(( samples % 588 ))
    pad=$(( (588 - r) % 588 ))

    if [[ "$pad" != "0" ]]; then
        seconds=$(awk -v p="$pad" 'BEGIN { printf "%.10f", p/44100 }')
        echo "  padding $pad samples ($seconds s)"
        sox "$tmp" "$tmp.pad.wav" pad 0 "$seconds"
        mv "$tmp.pad.wav" "$tmp"
    fi

    printf -v num "%02d" $i

    if [[ -f "$TRACKLIST" ]]; then
        name=$(sed -n "${i}p" "$TRACKLIST")
        outfile="${num}_${name}.wav"
    else
        outfile="${num}_$(basename "$f")"
    fi

    mv "$tmp" "$OUTDIR/$outfile"

    ((i++))

done

echo
echo "Verification CDDA sectors:"
echo

for f in "$OUTDIR"/*.wav; do
    echo "$f"
    soxi "$f" | grep "CDDA sectors"
done

echo
echo "Files ready in $OUTDIR"