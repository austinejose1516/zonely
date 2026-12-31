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
	xcodebuild -project Zonely.xcodeproj -scheme Zonely -configuration Release -derivedDataPath build/Release -quiet build

dmg: release
	scripts/make-dmg.sh
