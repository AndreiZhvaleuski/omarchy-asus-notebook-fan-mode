.PHONY: install validate look install-persist uninstall-persist test-persist

install:
	./scripts/install.sh

install-persist:
	./scripts/install-persist.sh

uninstall-persist:
	./scripts/uninstall-persist.sh

test-persist:
	./scripts/test-persist.sh

validate:
	omarchy plugin validate .

look:
	mkdir -p preview
	omarchy agent look plugin . --set previewMode=1 --out preview/overboost.png
	omarchy agent look plugin . --set previewMode=0 --out preview/balanced.png
	omarchy agent look plugin . --set previewMode=2 --out preview/silent.png
