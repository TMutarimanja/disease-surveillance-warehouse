-- =====================================================================
-- Reference data: census geography, reporting flags, disease categories
-- =====================================================================

INSERT INTO ops.census_region VALUES
    (1, 'Northeast'), (2, 'Midwest'), (3, 'South'), (4, 'West');

INSERT INTO ops.census_division VALUES
    (1, 'New England', 1),        (2, 'Middle Atlantic', 1),
    (3, 'East North Central', 2), (4, 'West North Central', 2),
    (5, 'South Atlantic', 3),     (6, 'East South Central', 3),
    (7, 'West South Central', 3), (8, 'Mountain', 4),
    (9, 'Pacific', 4);

-- Flags published alongside the weekly count (see CDC NNDSS reader's guide).
INSERT INTO ops.report_flag VALUES
    ('-', 'No reported cases',                                  true),
    ('N', 'Not reportable in this jurisdiction',                false),
    ('U', 'Unavailable: jurisdiction could not send / CDC could not process', false);

INSERT INTO ops.disease_category (category_name, description) VALUES
    ('Sexually transmitted',      'Chlamydia, gonorrhea, syphilis, chancroid'),
    ('Viral hepatitis',           'Hepatitis A, B and C'),
    ('Enteric / foodborne',       'Bacterial and parasitic infections spread through food or water'),
    ('Vaccine-preventable',       'Diseases with routine childhood or adult vaccines'),
    ('Vector-borne & zoonotic',   'Spread by ticks, mosquitoes or animals'),
    ('Invasive bacterial',        'Invasive bacterial disease not covered elsewhere'),
    ('Fungal',                    'Coccidioidomycosis, Candida auris'),
    ('Antimicrobial resistance',  'Carbapenemase-producing and vancomycin-resistant organisms'),
    ('Respiratory & other',       'Tuberculosis, Legionnaires'' disease and remaining conditions'),
    ('Rare / bioterrorism',       'High-consequence agents, usually zero cases');

-- Jurisdictions: states + DC come from the Census file (loaded in 04_transform.sql).
-- Reporting areas that are not states are added here.
INSERT INTO ops.jurisdiction (jurisdiction_name, jurisdiction_type, state_fips, division_code) VALUES
    ('American Samoa',            'territory',    '60', NULL),
    ('Guam',                      'territory',    '66', NULL),
    ('Northern Mariana Islands',  'territory',    '69', NULL),
    ('U.S. Virgin Islands',       'territory',    '78', NULL),
    ('Non-U.S. Residents',        'non_resident', NULL, NULL);
