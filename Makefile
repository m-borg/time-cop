.PHONY: build test app run clean

build:
	swift build

test:
	swift test

app:
	./scripts/bundle-app.sh

run: app
	pkill -x TimeCop || true
	open TimeCop.app

clean:
	rm -rf .build TimeCop.app
