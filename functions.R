#Sections overview
# 1. Check GeoPackage file exists
# 2. Identify GeoPackage layer
# 3. Prepare category filter
# 4. Build GeoPackage SQL query
# 5. Read GeoPackage layer
# 6. Check requested fields exist
# 7. Select requested fields
# 8. Check primary key
# 9. Report reading results
# 10. Connect to PostgreSQL
# 11. Create schema if necessary
# 12. Check if target table already exists, and if overwrite is OK
# 13. Upload spatial data to PostgreSQL/PostGIS
# 14. Add primary-key constraint
# 15. Report import results


# ============================================================================
# Import selected fields from a GeoPackage into PostgreSQL/PostGIS
# ============================================================================

import_pois_gpkg <- function(
    in_file,
    dbname,
    schema,
    table,
    layer,
    select_fields,
    primary_key,
    min_latitude,
    max_latitude,
    max_longitude,
    categories,
    overwrite
) {
  
  # --------------------------------------------------------------------------
  # 1. Check GeoPackage file exists
  # --------------------------------------------------------------------------
  message("Checking File")
  
  if (!file.exists(in_file)) {
    stop("GeoPackage file not found: ", in_file)
  }

  # --------------------------------------------------------------------------
  # 2. Identify GeoPackage layer
  #
  # If layer is not specified, use the first available layer.
  # If multiple layers exist, the user must specify one.
  # --------------------------------------------------------------------------
    message("Checking Layers")
  
  layers <- sf::st_layers(in_file)$name

  #no layers...
  if (length(layers) == 0) {
    stop("No readable layers found in the GeoPackage.")
  }
  
  ##many layers
  if (length(layers) > 1) {
    stop(
      "Multiple layers found: must specify the required layer: ",
      paste(layers, collapse = ", ")
    )
  }
  
  #default, use first layer
  if (is.null(layer)) {
    layer <- layers[1]    
  }


  if (!layer %in% layers) {
    stop(
      "Requested layer not found: ", layer,
      "\nAvailable layers: ",
      paste(layers, collapse = ", ")
    )
  }
  
  paste(layers, collapse = ", ")
  

  # --------------------------------------------------------------------------
  # 3. Prepare category filter
  #
  # NULL or an empty vector means no category filtering.
  # Otherwise, retain only matching main_category values.
  # --------------------------------------------------------------------------
    if (!is.null(categories)) {
    
    categories <- unique(
      trimws(as.character(categories))
    )
    
    categories <- categories[
      !is.na(categories) & categories != ""
    ]
    
    if (length(categories) == 0) {
      stop(
        "Categories were supplied but no valid category values remain."
      )
    }
  }
  
  # --------------------------------------------------------------------------
  # 4. Build GeoPackage SQL query
  # --------------------------------------------------------------------------
    message("Preparing extraction query...")
  
  conditions <- c(
    paste0(
      "lat BETWEEN ",
      min_latitude,
      " AND ",
      max_latitude
    ),
    paste0(
      "long < ",
      max_longitude
    )
  )
  
  # Add main_category condition when categories are supplied.
  
  if (!is.null(categories)) {
    
    # Escape single quotes to ensure valid SQL string literals.
    category_values <- paste0(
      "'",
      gsub("'", "''", categories, fixed = TRUE),
      "'"
    )
    
    conditions <- c(
      conditions,
      paste0(
        "main_category IN (",
        paste(category_values, collapse = ", "),
        ")"
      )
    )
  }
  
  # Build complete SQL query.
  
  sql_query <- paste0(
    'SELECT * FROM "', layer, '" WHERE ',
    paste(conditions, collapse = " AND ")
  )
  
  message("SQL query: ", sql_query)
  
  # --------------------------------------------------------------------------
  # 5. Read GeoPackage layer
  # --------------------------------------------------------------------------
  # message("Reading GeoPackage...")
  # df <- sf::st_read(
  #   dsn = in_file,
  #   layer = layer,
  #   query = paste0(
  #     'SELECT * FROM "', layer, '" ',
  #     "WHERE lat BETWEEN ", min_latitude, " AND ", max_latitude,
  #     " AND long < ", max_longitude
  #   ),
  #   quiet = TRUE
  # )
  
  message("Reading GeoPackage...")
  
  df <- sf::st_read(
    dsn = in_file,
    query = sql_query,
    quiet = TRUE
  )
  
  # --------------------------------------------------------------------------
  # 6. Check requested fields exist
  # --------------------------------------------------------------------------
  message("Checking fields...")
  
  missing_fields <- setdiff(
    select_fields,
    names(df)
  )
  
  if (length(missing_fields) > 0) {
    stop(
      "Requested fields not found: ",
      paste(missing_fields, collapse = ", "),
      "\nAvailable fields: ",
      paste(names(df), collapse = ", ")
    )
  }
  
  # --------------------------------------------------------------------------
  # 7. Select requested fields
  # --------------------------------------------------------------------------
    message("Selecting fields...")
  
  df_sf <- df |>
    dplyr::select(
      dplyr::all_of(select_fields)
    )

  # --------------------------------------------------------------------------
  # 8. Check primary key
  # --------------------------------------------------------------------------
  
  if (!is.null(primary_key)) {
    
    if (!primary_key %in% names(df_sf)) {
      stop(
        "Primary key field not found in selected fields: ",
        primary_key
      )
    }
    
    if (any(is.na(df_sf[[primary_key]]))) {
      stop("Primary key contains missing values.")
    }
    
    if (anyDuplicated(df_sf[[primary_key]]) > 0) {
      stop("Primary key contains duplicate values.")
    }
  }
  
  # --------------------------------------------------------------------------
  # 9. Report reading results
  # --------------------------------------------------------------------------
  message("...")
  message("GeoPackage read successfully.")
  message("Layer is: ", layer)
 # message("Records: ", nrow(df_sf))
 # message("Fields: ", paste(names(df_sf), collapse = ", "))
  
  message("Geometry column: ", attr(df_sf, "sf_column")  )
  message("CRS: ", sf::st_crs(df_sf)$input)
  message("Rows read: ", nrow(df_sf) )
  
  invisible(df_sf)

  
  # --------------------------------------------------------------------------
  # 10. Connect to PostgreSQL
  # --------------------------------------------------------------------------
  message(".")
  message("Connecting to database...")
  
  con <- tryCatch(
    
    DBI::dbConnect(
      RPostgres::Postgres(),
      host     = Sys.getenv("PGHOST"),
      port     = as.integer(Sys.getenv("PGPORT")),
      dbname   = Sys.getenv("PGDATABASE"),
      user     = Sys.getenv("PGUSER"),
      password = Sys.getenv("PGPASSWORD")
    ),
    
    error = function(e) {
      message(
        "Connection FAILED: ",
        conditionMessage(e)
      )
      NULL
    }
  )
  
  if (is.null(con)) {
    return(invisible(FALSE))
  }
  
  on.exit(DBI::dbDisconnect(con), add = TRUE)

  message("Connection OK.")

  invisible(TRUE)


  # --------------------------------------------------------------------------
  # 11. Create schema if necessary
  # --------------------------------------------------------------------------

  DBI::dbExecute(con,
    paste("CREATE SCHEMA IF NOT EXISTS",
      DBI::dbQuoteIdentifier(con, schema)
    )
  )

  # --------------------------------------------------------------------------
  # 12. Check if target table already exists, and if overwrite is OK
  # --------------------------------------------------------------------------

  table_id <- DBI::Id(schema = schema, table = table)

  if (DBI::dbExistsTable(con, table_id)) {

    if (overwrite) {

      DBI::dbRemoveTable(con, table_id)

    } else {

      stop(
        "Target table already exists and overwrite is set to FALSE: ",
        schema, ".", table
      )
    }
  }

  # --------------------------------------------------------------------------
  # 13. Upload spatial data to PostgreSQL/PostGIS
  #
  # Existing geometry is retained. Source CRS is preserved.
  # --------------------------------------------------------------------------
  message("Writing to database...")
  
  sf::st_write(
    obj = df_sf,
    dsn = con,
    layer = table_id,
    append = FALSE,
    quiet = TRUE
  )

  # --------------------------------------------------------------------------
  # 14. Add primary-key constraint
  # --------------------------------------------------------------------------

  message("Adding primary key...")
  
  if (!is.null(primary_key)) {
    

    DBI::dbExecute(con,
      paste0(
        "ALTER TABLE ", DBI::dbQuoteIdentifier(con, schema), 
        ".", DBI::dbQuoteIdentifier(con, table),
        " ADD CONSTRAINT ",
        DBI::dbQuoteIdentifier(con, paste0(table, "_pkey")),
        " PRIMARY KEY (",
        DBI::dbQuoteIdentifier(con, primary_key), ")" 
        )
    )
  }

  # --------------------------------------------------------------------------
  # 15. Report import results
  # --------------------------------------------------------------------------

  message("")
  message("GeoPackage import completed successfully: ", schema, ".", table)
  message("Source layer: ", layer)
  message("Records imported: ", nrow(df_sf))
  message("Fields imported: ",  paste(names(df_sf), collapse = ", ")
  )

  invisible(df_sf)
}



# ---- Connection test function------------------------------------------------
# When called, checks PostgreSQL connection.
# Returns TRUE on success.
test_connection <- function(db) {

  con <- tryCatch(

    DBI::dbConnect(
      RPostgres::Postgres(),
      host = db$host,
      port = db$port,
      dbname = db$dbname,
      user = db$user,
      password = db$password
    ),

    error = function(e) {
      message(
        "Connection FAILED: ",
        conditionMessage(e)
      )
      NULL
    }
  )

  if (is.null(con)) {
    return(invisible(FALSE))
  }

  on.exit(DBI::dbDisconnect(con))

  ver <- DBI::dbGetQuery(
    con,
    "SELECT version()"
  )[[1]]

  message("Connection OK.")
  message("  ", ver)

  invisible(TRUE)
}

