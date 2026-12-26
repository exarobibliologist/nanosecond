#!/bin/bash

# ==============================================================================
# CATEGORY: Fun & Games
# USAGE: juliantime  |  juliantime-stardate  |  juliantime-original
# DESCRIPTION: Real-time Local Modified Julian Date clock & fast pure-Bash PS1 stardate generator.
# ==============================================================================

juliantime-original() {
    while true; do
        local todayis hourtime minutetime secondtime julian jtime
        todayis=$(date +"%F")
        hourtime=$(date +"%H")
        minutetime=$(date +"%M")
        secondtime=$(date +"%S.%N" | head -c10)

        julian=$(( ( $(date +%s -d "$todayis") - $(date +%s -d 1968-05-24) ) / 86400 + 40000 ))
        jtime=$(echo "scale=9; ($hourtime / 24) + ($minutetime / 1440) + ($secondtime / 86400) + $julian" | bc -l)

        clear
        echo "Standard Gregorian Date"
        echo "$todayis $hourtime:$minutetime:$secondtime"
        echo "Local Modified Julian"
        echo "$jtime"
        sleep 0.05
    done
}

juliantime-stardate() {
    local now epoch hr min sec tz_offset tz_sign tz_hours tz_mins tz_sec
    local local_epoch julian seconds_today fraction fraction_str

    printf -v now '%(%s %H %M %S %z)T' -1
    read -r epoch hr min sec tz_offset <<< "$now"

    hr=$((10#$hr))
    min=$((10#$min))
    sec=$((10#$sec))

    tz_sign=${tz_offset:0:1}
    tz_hours=${tz_offset:1:2}
    tz_mins=${tz_offset:3:2}
    tz_sec=$(( 10#$tz_hours * 3600 + 10#$tz_mins * 60 ))

    if [[ "$tz_sign" == "-" ]]; then
        local_epoch=$(( epoch - tz_sec ))
    else
        local_epoch=$(( epoch + tz_sec ))
    fi

    julian=$(( (local_epoch / 86400) + 40587 ))
    seconds_today=$(( hr * 3600 + min * 60 + sec ))
    fraction=$(( seconds_today * 1000000000 / 86400 ))
    printf -v fraction_str "%09d" "$fraction"

    CURRENT_STARDATE="SD ${julian}.${fraction_str}"
}

juliantime() {
    python3 "$NANOSECOND_DIR/Python/julian_clock.py"
}