FROM rocker/r-ver:4.4.2

RUN apt-get update && apt-get install -y --no-install-recommends \
    libcurl4-openssl-dev \
    libssl-dev \
    libxml2-dev \
    libsodium-dev \
    zlib1g-dev \
  && rm -rf /var/lib/apt/lists/*

RUN Rscript -e 'install.packages(c("Rcpp", "rlang", "yaml", "jsonlite", "xml2", "plumber"), repos = "https://cloud.r-project.org")'

WORKDIR /app
COPY . /app

RUN R CMD INSTALL --no-multiarch --with-keep.source /app

ENV PORT=8080
EXPOSE 8080

CMD ["Rscript", "-e", "port <- as.integer(Sys.getenv('PORT', '8080')); plumber::pr(system.file('api', 'plumber.R', package = 'gradetrige'))$run(host = '0.0.0.0', port = port)"]
