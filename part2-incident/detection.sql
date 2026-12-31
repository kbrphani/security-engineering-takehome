-- SQLite 3.38+ with JSON support. Bind the exact newline-delimited export path
-- in the sqlite3 CLI with .parameter set :log /path/to/cloudtrail.jsonl
-- Run: .read detection.sql
WITH RECURSIVE lines(line, rest) AS (
  SELECT '', CAST(readfile(:log) AS TEXT) || char(10)
  UNION ALL
  SELECT substr(rest, 1, instr(rest, char(10)) - 1),
         substr(rest, instr(rest, char(10)) + 1)
  FROM lines
  WHERE length(rest) > 0
),
events AS (
  SELECT json_extract(line, '$.eventTime') AS event_time,
         json_extract(line, '$.eventName') AS event_name,
         json_extract(line, '$.userIdentity.arn') AS principal,
         json_extract(line, '$.userIdentity.accessKeyId') AS key_id,
         json_extract(line, '$.sourceIPAddress') AS source_ip,
         json_extract(line, '$.awsRegion') AS region,
         json_extract(line, '$.errorCode') AS error_code
  FROM lines
  WHERE json_valid(line)
)
SELECT event_time, event_name, principal, key_id, source_ip, region, error_code
FROM events
WHERE principal = 'arn:aws:iam::111122223333:user/svc-report-export'
  AND (coalesce(source_ip, '') <> '192.0.2.200'
       OR event_name IN ('CreateAccessKey', 'UpdateAccessKey', 'DeleteAccessKey'))
ORDER BY event_time;
