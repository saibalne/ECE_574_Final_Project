#!/bin/bash

CSV_FILE=results/bug_matrix.csv

sizes=("small" "medium" "full")

bugs=(
"BASELINE"
"BUG_WSTRB_IGNORED"
"BUG_BVALID_DROP"  
"BUG_RDATA_UNSTABLE"
"BUG_SLVERR"        
"BUG_RVALID_HIGH"  
"BUG_EARLY_WRITE" 
)

# Clear results/bug_matrix.csv
echo "BUG,SIZE,PASS,FAIL,TIME" > $CSV_FILE

# Bug runs
for size in "${sizes[@]}"; do
    for bug in "${bugs[@]}"; do
        echo "Starting run for $bug with size $size"

        SECONDS=0
        # Run FPV
        if [[ "$bug" == "BASELINE" ]]; then
            # Baseline runs have no bugs
            scripts/run_fpv.sh "${bug}" --size $size
        else
            scripts/run_fpv.sh "${bug}" --size $size --define $bug
        fi
            

        # Save time
        runtime=$SECONDS;

        # Result is in results/${bug}_${size}
        summary=results/${bug}_${size}/fpv_summary.txt
        passing=$(grep "proven" $summary | tr -cd "0-9")
        failing=$(grep "falsified" $summary | tr -cd "0-9")
        if [[ -z "$failing" ]] ; then
            failing="0"
        fi

        echo "$bug,$size,$passing,$failing,$runtime" >> $CSV_FILE


    done
done


