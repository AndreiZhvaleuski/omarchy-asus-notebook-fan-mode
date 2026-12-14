.PHONY: install validate look

install:
	./scripts/install.sh

validate:
	omarchy plugin validate .

look:
	mkdir -p preview
	omarchy agent look plugin . --set previewMode=1 --out preview/turbo.png
	omarchy agent look plugin . --set previewMode=0 --out preview/balanced.png
	omarchy agent look plugin . --set previewMode=2 --out preview/silent.png
