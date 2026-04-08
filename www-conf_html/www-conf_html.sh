#!/bin/bash

FILE1="/var/www/html/cpp/home/links.htm"
FILE2="/var/www/html/index.html"

TS=$(date +%F_%H%M%S)

echo "Creating backups"

cp "$FILE1" "${FILE1}.bak.$TS"
cp "$FILE2" "${FILE2}.bak.$TS"

echo "Updating hostname in links.htm"
sed -i 's/thuner-gw\.cpp\.ualberta\.ca/thuner-gw07.cpp.ualberta.ca/g' "$FILE1"

echo "Updating hostname in index.html"
sed -i 's/thuner-gw\.cpp\.ualberta\.ca/thuner-gw07.cpp.ualberta.ca/g' "$FILE2"

echo "Verifying changes"
grep -r "thuner-gw07" "$FILE1" "$FILE2"

echo "Done"
echo "Backups saved with suffix .bak.$TS"
