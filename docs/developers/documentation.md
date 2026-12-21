# Documentation

These pages are generated with mkdocs.

To set things up, perform the following steps.

```
python3 -m venv venvhpo
source venvhpo/bin/activate
pip install --upgrade pip
pip install mkdocs
pip install mkdocs-material
pip install mkdocs-material-extensions
```

To start a local server, enter:
```
mkdocs serve
```

Pushing to `master` deploys the site automatically (`.github/workflows/docs.yml`).
 