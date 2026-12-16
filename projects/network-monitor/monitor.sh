#!/bin/sh

# Reads client.conf (name,IP per line) from the same folder as this script.
conf="$(dirname "$0")/client.conf"

while IFS= read -r line; do
    device=$(echo $line | cut -d ',' -f 1)
    ip=$(echo $line | cut -d ',' -f 2)
    ping $ip -c 3 > /dev/null 2>&1
    if [ $? -eq 0 ]; then
        echo "CONFIRMED | $device | $ip"
    else
        echo "UNCONFIRMED | $device | $ip"
    fi
done < "$conf"
