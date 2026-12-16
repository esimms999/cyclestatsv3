# Keep the R version and Ubuntu release in line with pkg.lock
# (see "r_version" and "os" at the top of that file).
FROM rocker/r-ver:4.6.2

# System libraries required by R package dependencies
RUN apt-get update && apt-get install -y --no-install-recommends \
    libcurl4-openssl-dev \
    libssl-dev \
    libxml2-dev \
    libuv1 \
    && rm -rf /var/lib/apt/lists/*

# Install pak, which installs the exact package versions recorded in pkg.lock
RUN Rscript -e 'install.packages("pak", repos = sprintf( \
      "https://r-lib.github.io/p/pak/stable/%s/%s/%s", \
      .Platform$pkgType, R.Version()$os, R.Version()$arch))'

# Cache dependency installation separately from app source.
# Only pkg.lock is copied here so this layer is reused when
# only the app code changes (not its dependencies).
# Refresh the lockfile with an EMPTY library, otherwise pak records locally
# installed packages ("installed::<path>") that don't exist in the container:
#   pak::lockfile_create("deps::.", dependencies = TRUE,
#                        lib = file.path(tempdir(), "emptylib"))
COPY pkg.lock /build/cyclestatsv3/pkg.lock
RUN Rscript -e 'pak::lockfile_install("/build/cyclestatsv3/pkg.lock")'

# Fail early (with a readable error) if any dependency can't be loaded,
# e.g. because of a missing system library.
RUN Rscript -e 'for (p in c("bsicons","bslib","dplyr","DT","ggplot2","golem","markdown","plotly","shiny","shinyjs")) { cat("Loading", p, "\n"); loadNamespace(p) }'

# Copy full source and install the package (dependencies are already installed)
COPY . /build/cyclestatsv3
RUN R CMD INSTALL --no-deps /build/cyclestatsv3

EXPOSE 3838

CMD ["Rscript", "-e", \
     "cyclestatsv3::run_app(options = list(host = '0.0.0.0', port = 3838))"]
