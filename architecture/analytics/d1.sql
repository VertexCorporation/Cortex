-- Standard SQL. Substitute the GA4 export dataset. Use mature days after rollout.
DECLARE first_day DATE DEFAULT DATE_SUB(CURRENT_DATE('Europe/Istanbul'), INTERVAL 17 DAY);
DECLARE last_day DATE DEFAULT DATE_SUB(CURRENT_DATE('Europe/Istanbul'), INTERVAL 4 DAY);
WITH events AS (
  SELECT user_pseudo_id AS uid, PARSE_DATE('%Y%m%d', event_date) AS day,
    event_timestamp AS ts, event_name AS ev, app_info.version AS ver, platform,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key='attempt_id') AS aid,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key='turn_kind') AS kind
  FROM `PROJECT.analytics_PROPERTY.events_*`
  WHERE _TABLE_SUFFIX BETWEEN FORMAT_DATE('%Y%m%d',first_day)
    AND FORMAT_DATE('%Y%m%d',DATE_ADD(last_day, INTERVAL 1 DAY))
    AND user_pseudo_id IS NOT NULL
), installs AS (
  SELECT uid, day AS d, ts AS opened, ver, platform FROM events
  WHERE ev='first_open' AND day<=last_day
  QUALIFY ROW_NUMBER() OVER(PARTITION BY uid ORDER BY ts)=1
), turns AS (
  SELECT uid, aid,
    MIN(IF(ev='send_requested',ts,NULL)) AS requested,
    MIN(IF(ev='message_dispatched',ts,NULL)) AS sent,
    MIN(IF(ev='successful_answer',ts,NULL)) AS answered,
    LOGICAL_OR(ev='response_started') AS streamed,
    LOGICAL_OR(ev='send_blocked') AS blocked,
    LOGICAL_OR(ev='response_failed') AS failed,
    LOGICAL_OR(ev='response_incomplete') AS partial_answer,
    LOGICAL_OR(ev='response_cancelled') AS cancelled,
    LOGICAL_OR(ev='response_redirected') AS redirected
  FROM events JOIN installs USING(uid)
  WHERE day=d AND ts>=opened AND aid IS NOT NULL AND kind='new'
  GROUP BY uid, aid
), first_turn AS (
  SELECT * FROM turns WHERE requested IS NOT NULL
  QUALIFY ROW_NUMBER() OVER(PARTITION BY uid ORDER BY requested,aid)=1
), visits AS (
  SELECT uid,d,ver,platform,
    LOGICAL_OR(day=d AND ev='chat_frame_ready') AS frame,
    LOGICAL_OR(day=d+1 AND ev='session_start') AS returned,
    LOGICAL_OR(day=d+1 AND ev='successful_answer') AS answer_d1
  FROM events JOIN installs USING(uid)
  GROUP BY uid,d,ver,platform
), outcomes AS (
 SELECT v.*, CASE
   WHEN requested IS NULL AND frame THEN 'frame_without_request'
   WHEN requested IS NULL THEN 'no_frame_or_request'
   WHEN blocked THEN 'blocked'
   WHEN cancelled THEN 'cancelled'
   WHEN redirected THEN 'redirected'
   WHEN sent IS NULL THEN 'dispatch_unknown'
   WHEN failed AND streamed THEN 'failed_after_chunk'
   WHEN failed THEN 'failed_before_chunk'
   WHEN partial_answer THEN 'incomplete'
   WHEN answered>=sent AND sent>=requested THEN 'completed'
   ELSE 'unresolved' END AS outcome,
   EXISTS(SELECT 1 FROM turns t WHERE t.uid=v.uid AND t.requested>f.answered) AS continued
 FROM visits v LEFT JOIN first_turn f USING(uid)
)
SELECT d,platform,ver,outcome,COUNT(*) AS installs,
 COUNTIF(continued) AS continued_d0, COUNTIF(returned) AS d1_users,
 COUNTIF(answer_d1) AS d1_answer_users, AVG(IF(returned,1.0,0.0)) AS d1
FROM outcomes GROUP BY d,platform,ver,outcome ORDER BY d,platform,ver,installs DESC;
