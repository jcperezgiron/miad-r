# actualizar_web.R ------------------------------------------------------------
#
# Actualiza la web del curso a partir de la carpeta ../material, que sigue
# siendo la única fuente: los .qmd se editan allí, nunca en esta carpeta.
#
# Qué hace:
#   1. Copia desde ../material los .qmd que aparecen en el menú de _quarto.yml,
#      estilos.scss y las imágenes (img/) y datos (data/) que esos .qmd usan.
#   2. Genera la web en docs/.
#   3. Comprueba que están todas las páginas y que la prueba de la guía de
#      instalación ha salido bien.
#
# Uso: abre miad-r.Rproj en RStudio y ejecuta  source("actualizar_web.R")
# Después, en GitHub Desktop: escribe un resumen, «Commit to main» y «Push origin».
#
# Para publicar un tema nuevo, añade su línea al menú «Temas» de _quarto.yml.
# -----------------------------------------------------------------------------

origen <- file.path("..", "material")

if (!file.exists("_quarto.yml")) {
  stop("Ejecuta este script desde la carpeta miad-r (abre miad-r.Rproj).")
}
if (!dir.exists(origen)) {
  stop("No encuentro la carpeta del material en ", normalizePath(origen, mustWork = FALSE))
}

# 1. Qué se publica: los .qmd del menú ------------------------------------------
config  <- yaml::read_yaml("_quarto.yml")
menu    <- unlist(config$website$navbar$left)   # incluye los submenús, como «Temas»
paginas <- unname(menu[grepl("href$", names(menu))])
paginas <- setdiff(paginas[grepl("\\.qmd$", paginas)], "index.qmd")

sobrantes <- setdiff(list.files(pattern = "\\.qmd$"), c("index.qmd", paginas))
if (length(sobrantes) > 0) {
  warning("Estos .qmd no están en el menú, pero se publicarán igualmente: ",
          paste(sobrantes, collapse = ", "), ". Bórralos si no deben estar en la web.",
          call. = FALSE)
}

copiar <- function(archivo) {
  desde <- file.path(origen, archivo)
  if (!file.exists(desde)) {
    # Una ruta data/ que no existe suele ser un archivo que el propio tema
    # escribe (p. ej. con write_csv), así que no se avisa.
    if (!startsWith(archivo, "data/")) warning("No existe en material: ", archivo, call. = FALSE)
    return(FALSE)
  }
  dir.create(dirname(archivo), recursive = TRUE, showWarnings = FALSE)
  file.copy(desde, archivo, overwrite = TRUE, copy.date = TRUE)
}

faltan <- paginas[!file.exists(file.path(origen, paginas))]
if (length(faltan) > 0) {
  stop("El menú incluye páginas que no están en material: ", paste(faltan, collapse = ", "))
}

invisible(lapply(c(paginas, "estilos.scss"), copiar))

# Imágenes y datos que usan las páginas publicadas
recursos <- unique(unlist(lapply(paginas, function(p) {
  texto <- readLines(p, encoding = "UTF-8", warn = FALSE)
  regmatches(texto, gregexpr("(img|data)/[^][()[:space:]\"'<>`{}]+", texto))
})))
recursos <- sub("[.,;:]+$", "", recursos)   # por si la ruta va al final de una frase
invisible(lapply(recursos, copiar))

message("Copiados de material: ", length(paginas), " páginas y ",
        length(recursos), " imágenes o datos.")

# 2. Generar la web --------------------------------------------------------------
buscar_quarto <- function() {
  exe <- if (.Platform$OS.type == "windows") "quarto.exe" else "quarto"
  pandoc <- Sys.getenv("RSTUDIO_PANDOC")
  candidatos <- c(
    Sys.getenv("QUARTO_PATH"),
    Sys.which("quarto"),
    if (nzchar(pandoc)) file.path(c(dirname(pandoc), dirname(dirname(pandoc))), exe),
    "C:/Program Files/RStudio/resources/app/bin/quarto/bin/quarto.exe",
    "/Applications/RStudio.app/Contents/Resources/app/quarto/bin/quarto"
  )
  candidatos <- candidatos[nzchar(candidatos) & file.exists(candidatos)]
  if (length(candidatos) == 0) NA_character_ else unname(candidatos[1])
}

quarto <- buscar_quarto()
if (is.na(quarto)) {
  message("No encuentro Quarto desde R. Genera la web con el botón ",
          "«Render Website» de la pestaña Build de RStudio.")
} else {
  Sys.setenv(QUARTO_R = R.home("bin"))   # que Quarto use este mismo R
  estado <- system2(quarto, "render")
  if (!identical(estado, 0L)) stop("Quarto no ha podido generar la web: mira los mensajes de arriba.")

  # 3. Comprobaciones ------------------------------------------------------------
  html <- file.path("docs", sub("\\.qmd$", ".html", c("index.qmd", paginas)))
  if (any(!file.exists(html))) {
    stop("Faltan páginas en docs/: ", paste(html[!file.exists(html)], collapse = ", "))
  }
  # Si este ordenador no tiene los paquetes, la prueba 1 de la guía no dibuja
  # el gráfico y en la web saldría «Faltan estos paquetes».
  guia <- file.path("docs", "guia_instalacion.html")
  if (file.exists(guia) &&
      !any(grepl("fig-prueba-1.png", readLines(guia, encoding = "UTF-8", warn = FALSE), fixed = TRUE))) {
    warning("En la guía de instalación, la prueba 1 dice «Faltan estos paquetes»: ",
            "instala en este ordenador los paquetes del apartado 4 y vuelve a ejecutar ",
            "el script antes de publicar.", call. = FALSE)
  } else {
    message("Web lista en docs/. Ahora, en GitHub Desktop: resumen, «Commit to main» y «Push origin».")
  }
}
