# Municipality codes from TSE and IBGE

TSE identifies municipalities with its own codes, which differ from the
IBGE codes used by census data and maps. This table matches the two, one
row per municipality. Column names follow geobr, so `code_muni` joins
directly to the output of `geobr::read_municipality()`.

## Usage

``` r
municipios
```

## Format

A tibble with one row per municipality:

- code_muni:

  IBGE municipality code, 7 digits.

- name_muni:

  Municipality name in IBGE records.

- code_state:

  IBGE state code, 2 digits.

- abbrev_state:

  State abbreviation.

- code_muni_tse:

  TSE municipality code, as in `cd_municipio`.

- name_muni_tse:

  Municipality name in TSE records. A few differ from IBGE spellings, so
  join on codes, not names.

## Source

TSE, "Códigos oficiais de UF e municípios segundo o TSE e o IBGE",
generated on 2026-12-06.
<https://dadosabertos.tse.jus.br/dataset/codigos-oficiais-de-uf-e-municipios-segundo-o-tse-e-o-ibge>

## Details

Sections abroad have TSE codes but no IBGE code, so they are not in this
table.

## Examples

``` r
municipios[municipios$code_muni_tse == 71072, ]
#> # A tibble: 1 × 6
#>   code_muni name_muni code_state abbrev_state code_muni_tse name_muni_tse
#>       <int> <chr>          <int> <chr>                <int> <chr>        
#> 1   3550308 São Paulo         35 SP                   71072 São Paulo    
```
