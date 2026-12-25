#!/usr/bin/env bash
set -euo pipefail

BIN="./bin/main"
OUT="res"
MD="benchmark.md"
NUM_RUNS=${1:-5} # Number of runs, 5 by default

echo "Running benchmark $NUM_RUNS times..."

wall_times_file=$(mktemp)
time_output_tmp=$(mktemp)

# In case of cleanup, make sure we remove temp files
trap 'rm -f "$wall_times_file" "$time_output_tmp" "$OUT"' EXIT

for i in $(seq 1 "$NUM_RUNS"); do
    echo -n "Run $i/$NUM_RUNS... "
    # Run benchmark
    /usr/bin/time -v "$BIN" > "$OUT" 2> "$time_output_tmp"

    wall_raw=$(grep "Elapsed (wall clock) time" "$time_output_tmp" | sed 's/.*: //')
    # convert M:SS.ss to seconds, being locale-independent
    echo "$wall_raw" | LC_NUMERIC=C awk -F: '{if (NF>1) print $1 * 60 + $2; else print $1}' >> "$wall_times_file"
    echo "done ($wall_raw)."
done

# Calculate statistics, being locale-independent
stats=$(LC_NUMERIC=C sort -n "$wall_times_file" | LC_NUMERIC=C awk '
  {
    a[NR] = $1
  }
  END {
    if (NR == 0) {
        print "0 0 0 0";
        exit;
    }
    sum=0
    for (i=1; i<=NR; i++) {
      sum += a[i]
    }
    avg = sum / NR
    if (NR % 2 == 1) {
      median = a[int(NR/2)+1]
    } else {
      median = (a[NR/2] + a[NR/2+1]) / 2
    }
    printf "%.3f %.3f %.3f %.3f", a[1], a[NR], avg, median
  }
')
read -r min_wall max_wall avg_wall median_wall <<< "$stats"

# Get other stats from the last run
user=$(grep "User time (seconds)" "$time_output_tmp" | awk '{print $NF}')
sys=$(grep "System time (seconds)" "$time_output_tmp" | awk '{print $NF}')
cpu=$(grep "Percent of CPU this job got" "$time_output_tmp" | awk '{print $NF}')
rss=$(grep "Maximum resident set size" "$time_output_tmp" | awk '{print $NF}')
minor=$(grep "Minor (reclaiming a frame) page faults" "$time_output_tmp" | awk '{print $NF}')
major=$(grep "Major (requiring I/O) page faults" "$time_output_tmp" | awk '{print $NF}')

timestamp=$(date "+%Y-%m-%d %H:%M:%S")

# Create markdown table if needed
if [ ! -f "$MD" ]; then
    cat > "$MD" <<EOF
# 1BRC Benchmark Results

| Timestamp | Wall (Median) | Min | Max | Avg | Runs | User | Sys | CPU | Max RSS (KB) | Minor PF | Major PF | Version |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
EOF
fi

# Append results
# Using single quotes for format string for robustness and one line to avoid continuation issues
printf '| %s | %.3f s | %.3f s | %.3f s | %.3f s | %d | %s | %s | %s | %s | %s | %s | |
' "$timestamp" "$median_wall" "$min_wall" "$max_wall" "$avg_wall" "$NUM_RUNS" "$user" "$sys" "$cpu" "$rss" "$minor" "$major" >> "$MD"

echo "Benchmark appended to $MD"

#### This file has been generaed using AI tool