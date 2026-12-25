#!/usr/bin/sh
# Runs the parser several times, records each wall-clock time.
# and checks each run;s output against a trusted reference file.


set -eu

BIN=./bin/main
FILE=measurements.txt
REF=reference.out
RUNS=5

MODE="${1:-normal}"

case "$MODE" in
    normal)
        RAW=bench_raw.csv
        ;;
    clean)
        RAW=bench_raw_clean.csv
        ;;
    *)
        echo "Usage: $0 [clean]"
        exit 1
        ;;
esac


echo "run,seconds,output_matches" > "$RAW"

for i in $(seq 1 "$RUNS"); do
	echo "Iteration $i of $RUNS"

	if [ "$MODE" = "clean" ]; then
        echo "Dropping page cache..."
        sync
        sudo sh -c 'echo 1 > /proc/sys/vm/drop_caches'
    fi

	start=$(date +%s.%N)
	"$BIN" "$FILE" > run_out.txt
	end=$(date +%s.%N)

	secs=$(awk "BEGIN { print $end - $start }")

	if cmp -s run_out.txt "$REF"; then
		ok=yes
	else
		ok=no
	fi
	echo "$i,$secs,$ok" >> "$RAW"
done

echo "Raw results written to $RAW"
