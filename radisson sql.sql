USE radisson_capstone;

SELECT 'hotels' AS table_name, COUNT(*) AS total_rows FROM hotels
UNION ALL
SELECT 'rooms', COUNT(*) FROM rooms
UNION ALL
SELECT 'bookings', COUNT(*) FROM bookings
UNION ALL
SELECT 'occupancy', COUNT(*) FROM occupancy;

SELECT COUNT(*) FROM hotels;
SELECT COUNT(*) FROM rooms;
DESCRIBE hotels;
DESCRIBE rooms;
DESCRIBE bookings;
DESCRIBE occupancy;
DESCRIBE bookings;

SELECT DISTINCT booking_status
FROM bookings;

SELECT DISTINCT booking_platform
FROM bookings;

SELECT
    TRIM(booking_status) AS status,
    COUNT(*) AS total_bookings
FROM bookings
GROUP BY TRIM(booking_status)
ORDER BY total_bookings DESC;

SELECT
    booking_id,
    booking_date,
    check_in_date,
    checkout_date,
    cancellation_date
FROM bookings
LIMIT 10;

SELECT
    booking_id,
    property_id,
    booking_date,
    check_in_date,
    checkout_date,
    no_guests,
    room_category,
    booking_platform,
    ratings_given,
    booking_status,
    revenue_generated,
    revenue_realized,
    cancellation_date,
    COUNT(*) AS duplicate_count
FROM bookings
GROUP BY
    booking_id,
    property_id,
    booking_date,
    check_in_date,
    checkout_date,
    no_guests,
    room_category,
    booking_platform,
    ratings_given,
    booking_status,
    revenue_generated,
    revenue_realized,
    cancellation_date
HAVING COUNT(*) > 1;

SELECT
    booking_id,
    booking_date,
    check_in_date,
    booking_status
FROM bookings
WHERE STR_TO_DATE(booking_date, '%Y-%m-%d')
    > STR_TO_DATE(check_in_date, '%Y-%m-%d');
    
    SELECT
    booking_id,
    check_in_date,
    checkout_date,
    booking_status
FROM bookings
WHERE STR_TO_DATE(check_in_date, '%Y-%m-%d')
    = STR_TO_DATE(checkout_date, '%Y-%m-%d');
    
    SELECT
    booking_id,
    revenue_generated,
    revenue_realized
FROM bookings
WHERE revenue_realized > revenue_generated;

SELECT
    booking_id,
    ratings_given
FROM bookings
WHERE TRIM(ratings_given) <> ''
AND (
    TRIM(ratings_given) NOT REGEXP '^[0-9]+(\\.[0-9]+)?$'
    OR CAST(TRIM(ratings_given) AS DECIMAL(5,2)) < 1
    OR CAST(TRIM(ratings_given) AS DECIMAL(5,2)) > 5
);

SELECT
    UPPER(TRIM(booking_platform)) AS clean_platform,
    COUNT(*) AS total_bookings
FROM bookings
GROUP BY UPPER(TRIM(booking_platform))
ORDER BY total_bookings DESC;

CREATE OR REPLACE VIEW clean_bookings AS
SELECT
    booking_id,
    property_id,
    STR_TO_DATE(booking_date, '%Y-%m-%d') AS booking_date,
    STR_TO_DATE(check_in_date, '%Y-%m-%d') AS check_in_date,
    STR_TO_DATE(checkout_date, '%Y-%m-%d') AS checkout_date,
    no_guests,
    UPPER(TRIM(room_category)) AS room_category,
    UPPER(TRIM(booking_platform)) AS booking_platform,
    NULLIF(TRIM(ratings_given), '') AS ratings_given,
    TRIM(booking_status) AS booking_status,
    revenue_generated,
    revenue_realized,
    STR_TO_DATE(
        NULLIF(TRIM(cancellation_date), ''),
        '%Y-%m-%d'
    ) AS cancellation_date
FROM (
    SELECT *,
        ROW_NUMBER() OVER (
            PARTITION BY
                booking_id, property_id, booking_date,
                check_in_date, checkout_date, no_guests,
                room_category, booking_platform, ratings_given,
                booking_status, revenue_generated,
                revenue_realized, cancellation_date
            ORDER BY booking_id
        ) AS rn
    FROM bookings
) AS cleaned
WHERE rn = 1;

SELECT COUNT(*) AS clean_booking_rows
FROM clean_bookings;

SELECT
    CASE
        WHEN MONTH(check_in_date) >= 4
        THEN CONCAT('FY', YEAR(check_in_date), '-', 
                    RIGHT(YEAR(check_in_date) + 1, 2))
        ELSE CONCAT('FY', YEAR(check_in_date) - 1, '-',
                    RIGHT(YEAR(check_in_date), 2))
    END AS financial_year,

    COUNT(*) AS total_bookings,

    ROUND(
        SUM(booking_status = 'Cancelled') * 100.0 / COUNT(*), 2
    ) AS cancellation_rate,

    ROUND(
        SUM(booking_status = 'No Show') * 100.0 / COUNT(*), 2
    ) AS no_show_rate,

    SUM(revenue_generated) AS revenue_generated,

    SUM(revenue_realized) AS revenue_realized,

    ROUND(
        SUM(revenue_realized) * 100.0 /
        NULLIF(SUM(revenue_generated), 0), 2
    ) AS realisation_percentage

FROM clean_bookings
GROUP BY financial_year
ORDER BY financial_year;

SELECT
    MIN(check_in_date) AS first_check_in,
    MAX(check_in_date) AS last_check_in,
    COUNT(*) AS total_bookings
FROM clean_bookings;

SELECT
    booking_status,
    COUNT(*) AS total_bookings,
    SUM(revenue_generated) AS revenue_generated,
    SUM(revenue_realized) AS revenue_realized
FROM clean_bookings
GROUP BY booking_status;

SELECT
    booking_platform,
    COUNT(*) AS total_bookings,
    SUM(booking_status = 'Cancelled') AS cancelled_bookings,
    ROUND(
        SUM(booking_status = 'Cancelled') * 100.0 / COUNT(*),
        2
    ) AS cancellation_rate
FROM clean_bookings
GROUP BY booking_platform
ORDER BY cancellation_rate DESC;

SELECT
    room_category,
    COUNT(*) AS total_bookings,
    SUM(booking_status = 'Cancelled') AS cancelled_bookings,
    ROUND(
        SUM(booking_status = 'Cancelled') * 100.0 / COUNT(*),
        2
    ) AS cancellation_rate
FROM clean_bookings
GROUP BY room_category
ORDER BY cancellation_rate DESC;

SELECT
    no_guests,
    COUNT(*) AS total_bookings,
    SUM(booking_status = 'Cancelled') AS cancelled_bookings,
    ROUND(
        SUM(booking_status = 'Cancelled') * 100.0 / COUNT(*),
        2
    ) AS cancellation_rate
FROM clean_bookings
GROUP BY no_guests
ORDER BY no_guests;

SELECT
    CASE
        WHEN DATEDIFF(check_in_date, booking_date) <= 7
            THEN '0-7 Days'
        WHEN DATEDIFF(check_in_date, booking_date) <= 30
            THEN '8-30 Days'
        WHEN DATEDIFF(check_in_date, booking_date) <= 90
            THEN '31-90 Days'
        ELSE 'Above 90 Days'
    END AS lead_time_bucket,
    COUNT(*) AS total_bookings,
    SUM(booking_status = 'Cancelled') AS cancelled_bookings,
    ROUND(
        SUM(booking_status = 'Cancelled') * 100.0 / COUNT(*),
        2
    ) AS cancellation_rate
FROM clean_bookings
GROUP BY lead_time_bucket
ORDER BY MIN(DATEDIFF(check_in_date, booking_date));

SELECT
    booking_platform,
    COUNT(*) AS cancelled_bookings,
    SUM(
        DATEDIFF(check_in_date, cancellation_date) <= 2
    ) AS late_cancellations,
    ROUND(
        SUM(DATEDIFF(check_in_date, cancellation_date) <= 2)
        * 100.0 / COUNT(*), 2
    ) AS late_cancellation_percentage
FROM clean_bookings
WHERE booking_status = 'Cancelled'
  AND cancellation_date IS NOT NULL
GROUP BY booking_platform
ORDER BY late_cancellation_percentage DESC;

SELECT
    DATE_FORMAT(check_in_date, '%Y-%m') AS booking_month,
    COUNT(*) AS total_bookings,
    SUM(booking_status = 'Cancelled') AS cancelled_bookings,
    ROUND(
        SUM(booking_status = 'Cancelled') * 100.0 / COUNT(*), 2
    ) AS cancellation_rate
FROM clean_bookings
GROUP BY DATE_FORMAT(check_in_date, '%Y-%m')
ORDER BY booking_month;

SELECT
    h.property_name,
    COUNT(*) AS total_bookings,
    SUM(b.revenue_generated) AS revenue_generated,
    SUM(b.revenue_realized) AS revenue_realized,
    SUM(b.revenue_generated - b.revenue_realized) AS revenue_leakage
FROM clean_bookings b
JOIN hotels h
    ON b.property_id = h.property_id
GROUP BY h.property_name
ORDER BY revenue_leakage DESC;

SELECT
    booking_platform,
    COUNT(*) AS total_bookings,
    SUM(booking_status = 'No Show') AS no_shows,
    ROUND(
        SUM(booking_status = 'No Show') * 100.0 / COUNT(*), 2
    ) AS no_show_rate
FROM clean_bookings
GROUP BY booking_platform
ORDER BY no_show_rate DESC;

SELECT
    h.property_name,
    SUM(b.revenue_generated) AS revenue_generated,
    SUM(b.revenue_realized) AS revenue_realized,
    SUM(b.revenue_generated - b.revenue_realized) AS revenue_leakage,
    ROUND(
        SUM(b.revenue_generated - b.revenue_realized)
        * 100.0 / NULLIF(SUM(b.revenue_generated), 0),
        2
    ) AS leakage_percentage
FROM clean_bookings b
JOIN hotels h
    ON b.property_id = h.property_id
GROUP BY h.property_name
ORDER BY leakage_percentage DESC;




SELECT
    booking_id,
    property_id,
    booking_platform,
    check_in_date,
    DATEDIFF(check_in_date, booking_date) AS lead_days,

    (
        CASE
            WHEN DATEDIFF(check_in_date, booking_date) > 90 THEN 50
            WHEN DATEDIFF(check_in_date, booking_date) > 30 THEN 35
            WHEN DATEDIFF(check_in_date, booking_date) > 7 THEN 20
            ELSE 10
        END
        +
        CASE
            WHEN booking_platform IN
            ('GOIBIBO', 'BOOKING.COM', 'AGODA', 'EXPEDIA', 'MAKEMYTRIP')
            THEN 30
            ELSE 10
        END
    ) AS risk_score,

    CASE
        WHEN
            (
                CASE
                    WHEN DATEDIFF(check_in_date, booking_date) > 90 THEN 50
                    WHEN DATEDIFF(check_in_date, booking_date) > 30 THEN 35
                    WHEN DATEDIFF(check_in_date, booking_date) > 7 THEN 20
                    ELSE 10
                END
                +
                CASE
                    WHEN booking_platform IN
                    ('GOIBIBO', 'BOOKING.COM', 'AGODA', 'EXPEDIA', 'MAKEMYTRIP')
                    THEN 30
                    ELSE 10
                END
            ) >= 70 THEN 'High Risk'
        WHEN
            (
                CASE
                    WHEN DATEDIFF(check_in_date, booking_date) > 90 THEN 50
                    WHEN DATEDIFF(check_in_date, booking_date) > 30 THEN 35
                    WHEN DATEDIFF(check_in_date, booking_date) > 7 THEN 20
                    ELSE 10
                END
                +
                CASE
                    WHEN booking_platform IN
                    ('GOIBIBO', 'BOOKING.COM', 'AGODA', 'EXPEDIA', 'MAKEMYTRIP')
                    THEN 30
                    ELSE 10
                END
            ) >= 40 THEN 'Medium Risk'
        ELSE 'Low Risk'
    END AS risk_category

FROM clean_bookings
WHERE booking_status = 'Checked Out'
ORDER BY risk_score DESC;