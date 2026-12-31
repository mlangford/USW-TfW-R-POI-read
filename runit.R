# ============================================================================
# run_import.R  -  The script you run. Set up packages and Build functions
# firstOpen GTFS_Conversion_R.Rproj first so
# the working directory is the project root, then Source this file.
# ============================================================================
# Install + load all required packages first (safe on a fresh machine).
# Uses a plain relative path because {here} isn't loaded yet - this works as
# long as the RStudio project (.Rproj) is open, which sets the working dir.
source("setup_packages.R")
source(here::here("functions.R"))  # engine

# Tip: Then run test_connection.R to confirm the database is reachable.
# A validation summary is presented at the end (rows loaded, and
# whether each table's primary key, foreign keys and indexes were created).


df_sf <- import_pois_gpkg(
  in_file = "data/poi_uk.gpkg",
  dbname = "tfw-no",
  schema = "xecute_no_c",
  table = "pois_all",
  layer = NULL,
  select_fields = c(
    "postcode",
    "main_category",
    "alternate_category",
    "primary_name",
    "address",
    "geom",
    "id"
  ),
  
  primary_key = "id",
  
  min_latitude = 51.38,
  max_latitude = 53.44,
  max_longitude = -2.95,
  
  categories = c(
    "doctor",
    "pharmacy",
    "library",
    "post_office",
    "convenience_store",
    "grocery_store",
    "supermarket",
    "gym",
    "swimming pool"
  ),
  overwrite = TRUE
)

