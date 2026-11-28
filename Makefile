.PHONY: all install format format-check analyze test test-ui test-ci fix upgrade default check-updates debug-env check fmt vet lint clean veryclean deps serve deploy stage version gcloud

default: all

all: format-check analyze test test-ui

# get the path to this Makefile
TOP := $(dir $(lastword $(MAKEFILE_LIST)))
ROOT = $(realpath $(TOP))

APP_YAML = appengine/app.yaml
GOCLOUD = $(shell command -v gcloud 2> /dev/null)
PLAYWRIGHT = npx playwright

# Detect OS for portable sed -i
ifeq ($(shell uname), Darwin)
	SED_I := sed -i ""
else
	SED_I := sed -i
endif

# Prints out all the GO environment variables. Useful to see the state
# of what is going on with the GOPATH
debug-env:
	printenv | grep 'GO'

install:
	go mod download
	yarn install --frozen-lockfile

# Only update yarn if the package.json has changed.
yarn.lock: package.json
	yarn
	touch $@

deps: static/bower_components

static/bower_components: yarn.lock
	yarn install

check-updates:
	yarn ncu
	go mod tidy
	go get -u all

upgrade:
	go mod tidy
	go get -u ./...
	go mod tidy

format:
	gofmt -w .
	go tool goimports -w .

format-check:
	test -z "$$(gofmt -l .)"
	test -z "$$(go tool goimports -l .)"

fmt: format

vet:
	go vet ./...

lint:
	go tool staticcheck ./...

analyze: vet lint
	go tool govulncheck ./...

check: deps format-check analyze

test:
	go test ./...

test-ui: deps
	$(PLAYWRIGHT) test

test-ci: format-check analyze
	go test -race -shuffle=on -v ./...
	$(MAKE) test-ui

fix:
	gofmt -w .
	go tool goimports -w .
	go fix ./...

version: appengine/version.go

# TODO Move version into the app-engine directory
appengine/version.go: $(shell git ls-tree -r HEAD --name-only | grep -v /version.go$) .git/index
	# -ldflags "-X main.BuildTime `date '+%Y-%m-%d %T %Z'` -X main.Version `git describe --long --tags --dirty --always`"
	$(SED_I) "s/\(Version[^\"]*\"\)[^\"]*/\1`git describe --long --tags --dirty --always`/" appengine/version.go
	$(SED_I) "s/\(BuildTime[^\"]*\"\)[^\"]*/\1`date '+%Y-%m-%d %T %Z'`/" appengine/version.go

serve: version deps
	go run bramp.net/myip/appengine

gcloud:
ifndef GOCLOUD
	$(error "gcloud is not available. Please install the Google Cloud SDK https://cloud.google.com/sdk/docs")
endif

# Install but don't promote to the serving version
stage: gcloud version check
	echo "The following files will be uploaded to the staging environment:"
	gcloud meta list-files-for-upload

	echo "Now deploying to staging environment. This will not promote to the serving version, but will upload and install the new version. You can then test this version before promoting it to production."
	gcloud app deploy --project myip-158305 --appyaml $(APP_YAML) --no-promote --verbosity=info

deploy: gcloud version check
	gcloud app deploy --project myip-158305 --appyaml $(APP_YAML)

clean:
	rm -rf static/bower_components

veryclean: clean
	rm -rf node_modules
