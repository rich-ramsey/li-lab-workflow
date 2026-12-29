# LI Lab Workflow

A research workflow template for the [Learning and Instruction Lab](https://li.ethz.ch/) at ETH Zürich, covering experiment planning through to inference.

## Contents

| Chapter | Topic |
|---|---|
| 1. Planning | Simulate data, fit pilot models, determine sample size |
| 2. Preregistration | What to preregister and how |
| 3. Wrangling | Import, clean, and reshape data |
| 4. Modelling | Fit multilevel Bayesian regression models with CmdStan/brms |
| 5. Effects | Generate and communicate inferences |

## Reading the book

🔗 [rich-ramsey.github.io/li-lab-workflow/](https://rich-ramsey.github.io/li-lab-workflow/) 

## Reproducibility

All model fits and simulation outputs are pre-compiled and stored in `models/` and `data/`. The book renders from these saved outputs by default — no waiting for models to fit.

To refit a model or rerun simulations from scratch, set `eval: true` on the relevant chunk (marked `# set eval: true to refit`). 
Model fitting requires CmdStan.

## Contributing

Errors, suggestions, and perspectives are welcome via the issue tracker: https://github.com/rich-ramsey/li-lab-workflow/issues

## License

© Rich Ramsey (2026). 

Text and figures are licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).

Code licensed under the [MIT License](https://opensource.org/licenses/MIT).

The cover photo is used with permission © Emily S. Cross. It is not covered by the book's CC BY licence.

## Citation

Please cite as:

Ramsey, R. (2026). [*A Workflow for Experiment Planning and Data Analysis in Education Research*](https://rich-ramsey.github.io/li-lab-workflow/) (Version 1.0.0). doi: [10.5281/zenodo.25751282](https://doi.org/10.5281/zenodo.25751282).

[![DOI](https://zenodo.org/badge/DOI/10.5281/zenodo.25751282.svg)](https://doi.org/10.5281/zenodo.25751282)