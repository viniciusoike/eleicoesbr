# code_muni messages count the codes they list

    Code
      read_votes(2022, uf = "BR", code_muni = c(71072, 60011))
    Condition
      Error in `read_votes()`:
      ! `code_muni` takes 7-digit IBGE codes.
      x 71072 and 60011 look like TSE codes.
      i Pass TSE codes to `code_muni_tse` instead.

---

    Code
      read_votes(2022, uf = "BR", code_muni = 71072)
    Condition
      Error in `read_votes()`:
      ! `code_muni` takes 7-digit IBGE codes.
      x 71072 looks like a TSE code.
      i Pass TSE codes to `code_muni_tse` instead.

