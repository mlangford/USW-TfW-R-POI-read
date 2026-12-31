# ---- Connection setup -------------------------------------------------------
# Sets up the PostgreSQL connection details using data held in .Renviron 
db <- list(
  host     = Sys.getenv("PGHOST"),
  port     = as.integer(Sys.getenv("PGPORT")),
  dbname   = Sys.getenv("PGDATABASE"),
  user     = Sys.getenv("PGUSER"),
  password = Sys.getenv("PGPASSWORD")
)

# ---- Connection test --------------------------------------------------------
test_connection(db)



