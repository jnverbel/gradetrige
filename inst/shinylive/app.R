# Shinylive / WebR application entry point for gradetrige
# Export to static site when shiny + shinylive are installed:
#   shinylive::export(system.file("shinylive", package = "gradetrige"), "site")

library(shiny)
library(gradetrige)

ui <- fluidPage(
  titlePanel("gradetrige - Pre-Extraction GRADE Surveillance"),
  sidebarLayout(
    sidebarPanel(
      selectInput(
        "example", "Preloaded clinical example",
        choices = c(
          "Large trial resolving imprecision (RR, K=5)" = "ex1",
          "Consistent direction high I2 - Core GRADE 3 (SMD, K=6)" = "ex2",
          "Scarce evidence - Limited applicability (OR, K=2)" = "ex3"
        )
      ),
      sliderInput("n_new", "Candidate study sample size (participants)",
                  min = 50, max = 2400, value = 600, step = 50),
      sliderInput("mid", "Minimal Important Difference (MID)",
                  min = 0.05, max = 0.60, value = 0.20, step = 0.05),
      selectInput("profile", "Institutional YAML profile",
                  choices = c("default", "who", "oncology", "cardiology")),
      checkboxInput("new_harm", "Emerging serious adverse events (human override)", FALSE)
    ),
    mainPanel(
      h4("Editorial Triage Output"),
      verbatimTextOutput("triage_out")
    )
  )
)

server <- function(input, output, session) {
  output$triage_out <- renderPrint({
    ex <- input$example
    if (ex == "ex1") {
      base <- analyse_meta(
        yi = c(-0.42, -0.10, -0.35, 0.05, -0.28),
        sei = c(0.21, 0.18, 0.30, 0.25, 0.16),
        ni = c(180, 240, 90, 130, 310),
        measure = "RR", engine = "r"
      )
      prof <- grade_profile("low", risk_of_bias = -1L, imprecision = -1L,
                            baseline_risk = 0.15, mid_lower = -input$mid, mid_upper = input$mid)
    } else if (ex == "ex2") {
      base <- analyse_meta(
        yi = c(-0.55, -0.78, -0.48, -0.92, -0.62, -0.70),
        sei = c(0.06, 0.07, 0.06, 0.08, 0.06, 0.07),
        ni = c(600, 500, 650, 450, 620, 520),
        measure = "SMD", engine = "r"
      )
      prof <- grade_profile("high", mid_lower = -input$mid, mid_upper = input$mid)
    } else {
      base <- analyse_meta(
        yi = c(-0.40, -0.25), sei = c(0.22, 0.25), ni = c(160, 140),
        measure = "OR", engine = "r"
      )
      prof <- grade_profile("moderate", imprecision = -1L, baseline_risk = 0.20)
    }

    surveil_outcome(
      baseline = base,
      n_new = input$n_new,
      profile = prof,
      rules = load_grade_rules(input$profile),
      qualitative = qualitative_checklist(new_harm = isTRUE(input$new_harm)),
      engine = "r"
    )
  })
}

shinyApp(ui, server)
