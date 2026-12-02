-- inheritance.sql -- same hierarchy as prolog/inheritance.pl, resolved with WITH RECURSIVE.
-- The nearest class defining an attribute wins: ROW_NUMBER() ordered by depth.
DROP TABLE IF EXISTS is_a;
DROP TABLE IF EXISTS prop;
DROP TABLE IF EXISTS instance;

CREATE TABLE is_a     (child TEXT NOT NULL, parent TEXT NOT NULL);
CREATE TABLE prop     (cls TEXT NOT NULL, attr TEXT NOT NULL, val TEXT NOT NULL);
CREATE TABLE instance (obj TEXT NOT NULL, cls TEXT NOT NULL);

INSERT INTO is_a VALUES
    ('wheeled_vehicle', 'vehicle'), ('tracked_vehicle', 'vehicle'),
    ('truck', 'wheeled_vehicle'),   ('hmmwv', 'wheeled_vehicle'),
    ('fuel_truck', 'truck'),        ('cargo_truck', 'truck'),
    ('m1_abrams', 'tracked_vehicle');

INSERT INTO prop VALUES
    ('vehicle', 'armored', 'no'),         ('vehicle', 'crew', '1'),
    ('wheeled_vehicle', 'wheels', '4'),
    ('tracked_vehicle', 'wheels', '0'),   ('tracked_vehicle', 'armored', 'yes'),
    ('truck', 'wheels', '6'),             ('truck', 'crew', '2'),
    ('truck', 'payload_lb', '22000'),
    ('hmmwv', 'armored', 'yes'),
    ('fuel_truck', 'payload_lb', '20000'), ('fuel_truck', 'cargo', 'fuel'),
    ('cargo_truck', 'cargo', 'general'),
    ('m1_abrams', 'crew', '4');

INSERT INTO instance VALUES
    ('hmmwv_01', 'hmmwv'), ('fuel_07', 'fuel_truck'),
    ('cargo_12', 'cargo_truck'), ('tank_03', 'm1_abrams');

WITH RECURSIVE lineage (obj, cls, depth) AS (
    SELECT obj, cls, 0 FROM instance
    UNION ALL
    SELECT l.obj, i.parent, l.depth + 1
    FROM lineage l
    JOIN is_a i ON i.child = l.cls
),
ranked AS (
    SELECT l.obj, p.attr, p.val,
           ROW_NUMBER() OVER (PARTITION BY l.obj, p.attr ORDER BY l.depth) AS rn
    FROM lineage l
    JOIN prop p ON p.cls = l.cls
)
SELECT obj, attr, val
FROM ranked
WHERE rn = 1
ORDER BY obj, attr;
