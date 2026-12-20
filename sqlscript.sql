#create and use database
CREATE DATABASE IF NOT EXISTS spotify_tracks_and_audio_features;
USE spotify_tracks_and_audio_features;

#create tables
CREATE TABLE IF NOT EXISTS Artists (
    artist_id INT PRIMARY KEY,
    artists VARCHAR(600) NOT NULL
);

CREATE TABLE IF NOT EXISTS Albums (
    album_id INT PRIMARY KEY,
    artist_id INT NOT NULL,
    album_name VARCHAR(300) NOT NULL,
    FOREIGN KEY (artist_id) REFERENCES Artists(artist_id)
);

CREATE TABLE IF NOT EXISTS Track_Metrics (
    metric_id INT PRIMARY KEY,
    album_id INT NOT NULL,
    track_id CHAR(22) NOT NULL,
    track_name VARCHAR(600) NOT NULL,
    popularity INT NOT NULL,
    duration_ms INT NOT NULL,
    `duration_mm:ss` CHAR(5) NOT NULL,
    duration_text VARCHAR(40) NOT NULL,
    explicit INT NOT NULL,
    danceability DOUBLE NOT NULL,
    energy DOUBLE NOT NULL,
    `key` INT NOT NULL,
    loudness DOUBLE NOT NULL,
    mode INT NOT NULL,
    speechiness DOUBLE NOT NULL,
    acousticness DOUBLE NOT NULL,
    instrumentalness DOUBLE NOT NULL,
    liveness DOUBLE NOT NULL,
    live VARCHAR(10) NOT NULL,
    valence DOUBLE NOT NULL,
    tempo DOUBLE NOT NULL,
    time_signature INT NOT NULL,
    track_genre VARCHAR(50) NOT NULL,
    FOREIGN KEY (album_id) REFERENCES Albums(album_id),
    UNIQUE (track_id, track_genre)
);

# Import Artists csv
LOAD DATA LOCAL INFILE 'C:/Users/marka/Documents/BAKERMA/UCC/COURSES/IIDSAP/DSFP-Final Project Mark-Anthony Baker/imports/Artists.csv'
IGNORE INTO TABLE Artists
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ','
OPTIONALLY ENCLOSED BY '"'
ESCAPED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS;

-- Import Albums csv
LOAD DATA LOCAL INFILE 'C:/Users/marka/Documents/BAKERMA/UCC/COURSES/IIDSAP/DSFP-Final Project Mark-Anthony Baker/imports/Albums.csv'
IGNORE INTO TABLE Albums
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ','
OPTIONALLY ENCLOSED BY '"'
ESCAPED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS;

# Import Track Metrics csv
LOAD DATA LOCAL INFILE 'C:/Users/marka/Documents/BAKERMA/UCC/COURSES/IIDSAP/DSFP-Final Project Mark-Anthony Baker/imports/Track_Metrics.csv'
IGNORE INTO TABLE Track_Metrics
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ','
OPTIONALLY ENCLOSED BY '"'
ESCAPED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS;
# Verify imported records
SELECT COUNT(*) FROM Artists;
SELECT COUNT(*) FROM Albums;
SELECT COUNT(*) FROM Track_Metrics;


# Q1: Which track metrics stand out among the top 500 most popular songs?
# Group duplicate track IDs first, then rank by highest popularity.
WITH Top500 AS (
    SELECT track_id,
           MAX(popularity) AS popularity,
           AVG(danceability) AS danceability,
           AVG(energy) AS energy,
           AVG(acousticness) AS acousticness,
           AVG(instrumentalness) AS instrumentalness,
           AVG(liveness) AS liveness,
           AVG(speechiness) AS speechiness,
           AVG(valence) AS valence
    FROM Track_Metrics
    GROUP BY track_id
    ORDER BY popularity DESC, track_id
    LIMIT 500
)
SELECT COUNT(*) AS total_tracks,
       ROUND(AVG(popularity), 2) AS avg_popularity,
       ROUND(AVG(danceability), 4) AS avg_danceability,
       ROUND(AVG(energy), 4) AS avg_energy,
       ROUND(AVG(acousticness), 4) AS avg_acousticness,
       ROUND(AVG(instrumentalness), 4) AS avg_instrumentalness,
       ROUND(AVG(liveness), 4) AS avg_liveness,
       ROUND(AVG(speechiness), 4) AS avg_speechiness,
       ROUND(AVG(valence), 4) AS avg_valence
FROM Top500;

# Q2: Are live tracks more popular than studio tracks on average?
# Average each unique track's recorded popularity before comparing types,  so tracks listed in several genres do not receive extra weight.

WITH UniqueTracks AS (
    SELECT track_id, live, AVG(popularity) AS popularity
    FROM Track_Metrics
    WHERE live IN ('live', 'studio')
    GROUP BY track_id, live
)
SELECT live, COUNT(*) AS total_tracks,
       ROUND(AVG(popularity), 2) AS avg_popularity
FROM UniqueTracks
GROUP BY live
ORDER BY avg_popularity DESC;

# Q3: Among each genre, how does popularity scale with duration?
# Use duration bands and exclude groups with less than 10 songs.
SELECT track_genre,
       CASE
           WHEN duration_ms < 120000 THEN 'Under 2 mins'
           WHEN duration_ms < 180000 THEN '2 to <3 mins'
           WHEN duration_ms < 240000 THEN '3 to <4 mins'
           WHEN duration_ms < 300000 THEN '4 to <5 mins'
           ELSE '5+ mins'
       END AS duration_band,
       COUNT(*) AS total_tracks,
       ROUND(AVG(popularity), 2) AS avg_popularity,
       ROUND(AVG(duration_ms) / 60000.0, 2) AS avg_minutes
FROM Track_Metrics
GROUP BY track_genre, duration_band
HAVING COUNT(*) >= 10
ORDER BY track_genre, avg_minutes;

# Q4: What percentage of the top 100 most popular songs of each genre are explicit.
# Rank each genre separately. ROW_NUMBER restarts in each genre. Explicit is stored as 1 or 0.
WITH RankedTracks AS (
    SELECT track_genre, explicit,
           ROW_NUMBER() OVER (
               PARTITION BY track_genre
               ORDER BY popularity DESC, track_id
           ) AS genre_rank
    FROM Track_Metrics
)
SELECT track_genre, COUNT(*) AS top_tracks,
       SUM(explicit) AS explicit_tracks,
       ROUND(SUM(explicit) * 100.0 / COUNT(*), 2) AS explicit_percentage
FROM RankedTracks
WHERE genre_rank <= 100
GROUP BY track_genre
ORDER BY explicit_percentage DESC, track_genre;

# Q5: Which artist credits appear most often among the top 500 tracks?
# JOIN Track_Metrics to Albums and Artists, COUNT DISTINCT avoids double counting the same track credited to an artist across genres like in single vs album releases.
WITH Top500 AS (
    SELECT track_id, MAX(popularity) AS popularity
    FROM Track_Metrics
    GROUP BY track_id
    ORDER BY popularity DESC, CAST(track_id AS BINARY)
    LIMIT 500
)
SELECT r.artists, COUNT(DISTINCT t.track_id) AS top_tracks
FROM Top500 p
JOIN Track_Metrics t ON p.track_id = t.track_id
JOIN Albums a ON t.album_id = a.album_id
JOIN Artists r ON a.artist_id = r.artist_id
GROUP BY r.artist_id, r.artists
HAVING COUNT(DISTINCT t.track_id) >= 2
ORDER BY top_tracks DESC, r.artists;

# Q6: Which albums contain the most top-500 tracks?
# Join the three tables and count distinct tracks per album.
WITH Top500 AS (
    SELECT track_id, MAX(popularity) AS popularity
    FROM Track_Metrics
    GROUP BY track_id
    ORDER BY popularity DESC, CAST(track_id AS BINARY)
    LIMIT 500
)
SELECT a.album_name, r.artists,
       COUNT(DISTINCT t.track_id) AS top_tracks
FROM Top500 p
JOIN Track_Metrics t ON p.track_id = t.track_id
JOIN Albums a ON t.album_id = a.album_id
JOIN Artists r ON a.artist_id = r.artist_id
GROUP BY a.album_id, a.album_name, r.artists
HAVING COUNT(DISTINCT t.track_id) >= 2
ORDER BY top_tracks DESC, a.album_name;

# Q7: What percentage of the top 100 songs per genre are under 5 minutes?
# Test whether shorter tracks dominate the most popular songs.
WITH RankedTracks AS (
    SELECT track_genre, duration_ms,
           ROW_NUMBER() OVER (
               PARTITION BY track_genre
               ORDER BY popularity DESC, metric_id
           ) AS genre_rank
    FROM Track_Metrics
)
SELECT track_genre, COUNT(*) AS top_tracks,
       SUM(CASE WHEN duration_ms < 300000 THEN 1 ELSE 0 END) AS under_5_minutes,
       ROUND(100.0 * SUM(CASE WHEN duration_ms < 300000 THEN 1 ELSE 0 END)
             / COUNT(*), 2) AS under_5_percentage
FROM RankedTracks
WHERE genre_rank <= 100
GROUP BY track_genre
ORDER BY under_5_percentage DESC, track_genre;
