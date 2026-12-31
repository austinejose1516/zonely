# The same certificate as ClearShot and Relay. The team ID is in the certificate (OU).
TEAM = $(shell security find-certificate -c "Apple Development" -p | openssl x509 -noout -subject | sed -n 's/.*OU *= *\([A-Z0-9]*\).*/\1/p')

.PHONY: gen build run test release dmg

gen:
	xcodegen generate

build: gen
	xcodebuild -project Zonely.xcodeproj -scheme Zonely -configuration Debug -derivedDataPath build -quiet build

run: build
	open build/Build/Products/Debug/Zonely.app

test: gen
	xcodebuild -project Zonely.xcodeproj -scheme Zonely -configuration Debug -derivedDataPath build -quiet test

release: gen
	xcodebuild -project Zonely.xcodeproj -scheme Zonely -configuration Release -derivedDataPath build/Release -quiet \
	  CODE_SIGN_IDENTITY="Apple Development" DEVELOPMENT_TEAM=$(TEAM) build

dmg: release
	scripts/make-dmg.sh
