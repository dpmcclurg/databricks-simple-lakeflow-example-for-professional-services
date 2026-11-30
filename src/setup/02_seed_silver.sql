-- Synthetic, deterministic silver data. Every value comes from hash() of a
-- row number, so every workspace gets the same rows.
--
-- Each table is written with MERGE ... WHEN NOT MATCHED THEN INSERT: a rerun
-- adds nothing and never undoes a change a scenario made.
--
--   50 clients, 300 engagements, 3,600 budget rows, 120 timekeepers,
--   1,800 rates (3 rate types, one per year 2022 to 2026), 200,000 time
--   entries (work dates 2024-01-01 to 2026-10-31).

MERGE INTO ${catalog}.${silver_schema}.client t
USING (
  SELECT CAST(id AS INT) AS client_id,
         concat(element_at(array('Northwind','Bluewater','Cedar','Summit','Harbor','Ironwood','Lakeside','Meridian','Oakridge','Pinecrest',
                                 'Redstone','Silverline','Stonebridge','Westfield','Brightpath','Clearview','Evergreen','Granite','Highland','Riverside'),
                           CAST(pmod(id - 1, 20) + 1 AS INT)),
                ' ',
                element_at(array('Holdings','Partners','Group'), CAST(floor((id - 1) / 20) + 1 AS INT))) AS client_name,
         element_at(array('Manufacturing','Healthcare','Financial Services','Technology','Energy','Retail'), pmod(hash(id, 11), 6) + 1) AS industry,
         element_at(array('North America','Europe','Asia Pacific'), pmod(hash(id, 12), 3) + 1) AS region,
         false AS is_deleted,
         TIMESTAMP'2026-01-01 00:00:00' AS updated_at
  FROM range(1, 51)
) s
ON t.client_id = s.client_id
WHEN NOT MATCHED THEN INSERT *;

MERGE INTO ${catalog}.${silver_schema}.timekeeper t
USING (
  SELECT CAST(id AS INT) AS timekeeper_id,
         concat(element_at(array('Alex','Blake','Casey','Dana','Eli','Frankie','Gray','Harper','Indy','Jordan',
                                 'Kai','Logan','Morgan','Noel','Oakley','Parker','Quinn','Riley','Sam','Taylor'),
                           CAST(pmod(id - 1, 20) + 1 AS INT)),
                ' ',
                element_at(array('Adams','Brooks','Chen','Diaz','Evans','Foster','Garcia','Hughes','Ito','Jensen',
                                 'Khan','Lopez','Moore','Nguyen','Olsen','Patel','Reyes','Silva','Turner','Walsh'),
                           CAST(pmod(floor((id - 1) / 20) * 7 + id, 20) + 1 AS INT))) AS timekeeper_name,
         CASE WHEN id <= 12 THEN 'Partner' WHEN id <= 30 THEN 'Director' WHEN id <= 60 THEN 'Manager'
              WHEN id <= 95 THEN 'Senior' ELSE 'Analyst' END AS title,
         element_at(array('New York','Chicago','London','Toronto','Sydney'), pmod(hash(id, 41), 5) + 1) AS office,
         date_add(DATE'2010-01-01', pmod(hash(id, 42), 4000)) AS hire_date,
         true AS is_active,
         TIMESTAMP'2026-01-01 00:00:00' AS updated_at
  FROM range(1, 121)
) s
ON t.timekeeper_id = s.timekeeper_id
WHEN NOT MATCHED THEN INSERT *;

MERGE INTO ${catalog}.${silver_schema}.engagement t
USING (
  SELECT CAST(1000 + id AS INT) AS engagement_id,
         CAST(1 + pmod(hash(id, 21), 50) AS INT) AS client_id,
         concat(element_at(array('Annual review','Restructuring','Acquisition support','Regulatory filing',
                                 'Dispute support','System implementation','Cost review','Due diligence'), pmod(hash(id, 22), 8) + 1),
                ' ', CAST(1000 + id AS STRING)) AS engagement_name,
         element_at(array('Advisory','Audit','Tax','Litigation Support','Transactions','Compliance'), pmod(hash(id, 23), 6) + 1) AS practice_area,
         CAST(1 + pmod(hash(id, 24), 12) AS INT) AS engagement_partner_id,
         element_at(array('Hourly','Hourly','Hourly','Fixed fee','Capped'), pmod(hash(id, 25), 5) + 1) AS billing_type,
         CASE WHEN pmod(hash(id, 26), 5) = 0 THEN 'Closed' ELSE 'Open' END AS status,
         date_add(DATE'2023-01-01', pmod(hash(id, 27), 360)) AS open_date,
         CASE WHEN pmod(hash(id, 26), 5) = 0 THEN date_add(DATE'2026-01-01', pmod(hash(id, 28), 300)) END AS close_date,
         TIMESTAMP'2026-01-01 00:00:00' AS updated_at
  FROM range(1, 301)
) s
ON t.engagement_id = s.engagement_id
WHEN NOT MATCHED THEN INSERT *;

MERGE INTO ${catalog}.${silver_schema}.engagement_budget t
USING (
  SELECT CAST(1000 + e.id AS INT) AS engagement_id,
         add_months(DATE'2024-01-01', CAST(3 * q.id AS INT)) AS budget_period,
         CAST(40 + pmod(hash(e.id, q.id, 31), 360) AS DECIMAL(12,2)) AS budget_hours,
         CAST((40 + pmod(hash(e.id, q.id, 31), 360)) * (250 + 50 * pmod(hash(e.id, 32), 5)) AS DECIMAL(18,2)) AS budget_amount,
         TIMESTAMP'2026-01-01 00:00:00' AS updated_at
  FROM range(1, 301) e CROSS JOIN range(0, 12) q
) s
ON t.engagement_id = s.engagement_id AND t.budget_period = s.budget_period
WHEN NOT MATCHED THEN INSERT *;

MERGE INTO ${catalog}.${silver_schema}.timekeeper_rate t
USING (
  SELECT CAST(k.id AS INT) AS timekeeper_id,
         rt.rate_type,
         make_date(CAST(y.id AS INT), 1, 1) AS effective_date,
         CAST(round((CASE WHEN k.id <= 12 THEN 650 WHEN k.id <= 30 THEN 500 WHEN k.id <= 60 THEN 400
                          WHEN k.id <= 95 THEN 300 ELSE 200 END + 5 * pmod(hash(k.id, 51), 10))
                    * power(1.04, y.id - 2022) * rt.factor, 0) AS DECIMAL(12,2)) AS rate_amount,
         TIMESTAMP'2026-01-01 00:00:00' AS updated_at
  FROM range(1, 121) k
  CROSS JOIN range(2022, 2027) y
  CROSS JOIN (VALUES ('STANDARD', 1.00), ('DISCOUNTED', 0.85), ('PREMIUM', 1.20)) AS rt(rate_type, factor)
) s
ON t.timekeeper_id = s.timekeeper_id AND t.rate_type = s.rate_type AND t.effective_date = s.effective_date
WHEN NOT MATCHED THEN INSERT *;

MERGE INTO ${catalog}.${silver_schema}.time_entry t
USING (
  SELECT id AS time_entry_id,
         CAST(1 + pmod(hash(id, 61), 120) AS INT) AS timekeeper_id,
         CAST(1001 + pmod(hash(id, 62), 300) AS INT) AS engagement_id,
         date_add(DATE'2024-01-01', pmod(hash(id, 63), 1035)) AS work_date,
         CAST((1 + pmod(hash(id, 64), 32)) * 0.25 AS DECIMAL(6,2)) AS hours,
         CASE pmod(hash(id, 65), 10) WHEN 0 THEN 'DISCOUNTED' WHEN 1 THEN 'PREMIUM' ELSE 'STANDARD' END AS rate_type,
         element_at(array('Research','Client meeting','Drafting','Review','Analysis','Travel'), pmod(hash(id, 66), 6) + 1) AS narrative,
         CAST(date_add(DATE'2024-01-01', pmod(hash(id, 63), 1035) + 1) AS TIMESTAMP) AS posted_at
  FROM range(1, 200001)
) s
ON t.time_entry_id = s.time_entry_id
WHEN NOT MATCHED THEN INSERT *;

MERGE INTO ${catalog}.${silver_schema}.load_control t
USING (
  SELECT source_table, CAST(1 AS BIGINT) AS load_id, 'COMPLETE' AS status,
         TIMESTAMP'2026-01-01 00:00:00' AS started_at, TIMESTAMP'2026-01-01 00:05:00' AS completed_at
  FROM (VALUES ('client'), ('engagement'), ('engagement_budget'), ('timekeeper'), ('timekeeper_rate'), ('time_entry')) AS v(source_table)
) s
ON t.source_table = s.source_table AND t.load_id = s.load_id
WHEN NOT MATCHED THEN INSERT *;
