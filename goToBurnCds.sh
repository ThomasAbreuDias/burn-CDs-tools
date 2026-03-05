#!/usr/bin/env bash

set -e

DEVICE="/dev/sr0"
OUTDIR="cd_ready"

ARTIST="$1"
ALBUM="$2"
TRACKLIST="$3"

if [[ -z "$ARTIST" || -z "$ALBUM" ]]; then
  echo "Usage:"
  echo "./burn_cdda.sh \"ARTIST\" \"ALBUM\" [tracks.txt]"
  exit 1
fi

mkdir -p "$OUTDIR"

echo "Preparing WAV files..."

i=1

for f in *.wav; do

    printf -v num "%02d" $i

    tmp="$OUTDIR/tmp_$num.wav"

    rate=$(soxi -r "$f")
    bits=$(soxi -b "$f")
    ch=$(soxi -c "$f")

    if [[ "$rate" != "44100" || "$bits" != "16" || "$ch" != "2" ]]; then
        echo "Converting $f → CDDA"
        sox "$f" -r 44100 -b 16 -c 2 "$tmp"
    else
        cp "$f" "$tmp"
    fi

    samples=$(soxi -s "$tmp")

    r=$(( samples % 588 ))
    pad=$(( (588 - r) % 588 ))

    if [[ "$pad" != "0" ]]; then
        seconds=$(awk -v p="$pad" 'BEGIN { printf "%.10f", p/44100 }')
        echo "Padding $pad samples"
        sox "$tmp" "$tmp.pad.wav" pad 0 "$seconds"
        mv "$tmp.pad.wav" "$tmp"
    fi

    if [[ -f "$TRACKLIST" ]]; then
        title=$(sed -n "${i}p" "$TRACKLIST")
        outfile="${num}_${title}.wav"
    else
        outfile="${num}_$(basename "$f")"
    fi

    mv "$tmp" "$OUTDIR/$outfile"

    ((i++))

done


echo
echo "Generating TOC..."

TOC="disc.toc"

cat <<EOF > "$TOC"
CD_DA

CD_TEXT {
  LANGUAGE_MAP { 0 : EN }

  LANGUAGE 0 {
    TITLE "$ALBUM"
    PERFORMER "$ARTIST"
  }
}
EOF


for f in "$OUTDIR"/*.wav; do

title=$(basename "$f" .wav)

cat <<EOF >> "$TOC"

TRACK AUDIO
CD_TEXT {
  LANGUAGE 0 {
    TITLE "$title"
    PERFORMER "$ARTIST"
  }
}
FILE "$f" 0
EOF

done


echo
echo "Verification:"
for f in "$OUTDIR"/*.wav; do
  echo "$f"
  soxi "$f" | grep "CDDA sectors"
done


echo
echo "Burning CD..."
echo

cdrdao write \
  --device "$DEVICE" \
  --driver generic-mmc \
  --speed 8 \
  "$TOC"


echo 
echo "Done."