#!/usr/bin/env bash
set -euo pipefail

echo "==> Installing XcodeGen & Fastlane if missing..."
command -v xcodegen >/dev/null 2>&1 || brew install xcodegen
command -v bundle >/dev/null 2>&1 || gem install bundler

echo "==> Generating MemorialHillWeather.xcodeproj..."
xcodegen generate

echo "==> Installing Ruby gems..."
bundle install

echo "==> Building, signing, uploading to TestFlight, and inviting jeffrey.x.parker@gmail.com..."
bundle exec fastlane ios beta
