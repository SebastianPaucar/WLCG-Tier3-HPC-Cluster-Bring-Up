#!/bin/bash

BACKUP_DIR="/root"
TIMESTAMP=$(date +%F_%H-%M-%S)
BACKUP_FILE="$BACKUP_DIR/Full-ATLAS-Alberta-Web-Server-backup-$TIMESTAMP.tar.gz"
LOG_FILE="$BACKUP_DIR/FullBackup_$TIMESTAMP.log"

# Directories to backup
DIRS_TO_BACKUP=(
  "/var/www"
  "/etc/httpd"
  "/etc/pki/tls"
  "/var/log/httpd"
  "/home/Downloads/TWiki/twiki"
)

echo "Starting full web server backup..."
echo "Log file: $LOG_FILE"
echo ""

# -----------------------------
# Step 1: Show size estimate
# -----------------------------
echo "Estimating backup size..." | tee -a "$LOG_FILE"
du -sh "${DIRS_TO_BACKUP[@]}" | tee -a "$LOG_FILE"

TOTAL_SIZE=$(du -ch "${DIRS_TO_BACKUP[@]}" | grep total)
echo "Total size: $TOTAL_SIZE" | tee -a "$LOG_FILE"

echo "" | tee -a "$LOG_FILE"

# -----------------------------
# Step 2: Create backup
# -----------------------------
echo "Creating backup: $BACKUP_FILE" | tee -a "$LOG_FILE"

tar -czpf "$BACKUP_FILE" \
--one-file-system \
"${DIRS_TO_BACKUP[@]}" \
2>&1 | tee -a "$LOG_FILE"

# -----------------------------
# Step 3: Verify backup
# -----------------------------
echo "" | tee -a "$LOG_FILE"

if [[ -f "$BACKUP_FILE" ]]; then
  echo "Backup created successfully:" | tee -a "$LOG_FILE"
  ls -lh "$BACKUP_FILE" | tee -a "$LOG_FILE"
else
  echo "Error: backup failed" | tee -a "$LOG_FILE"
  exit 1
fi

echo ""
echo "Backup process completed." | tee -a "$LOG_FILE"
