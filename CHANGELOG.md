# Changelog

All notable changes to this project will be documented in this file.
The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).
Minor features that don't break backwards compatibility are released as patches.

## 0.7.5

### Fixed

- Evaluate the RBX files a file uses before it, directly or through the Ruby files it uses. A Ruby class whose superclass is in an RBX file that comes after it now loads. Ruby's autoload only loads Ruby files

## 0.7.4

### Added

- `Dirload.unload(path)` removes the constants a directory's files defined and lets its Ruby files be required again, so it can be loaded again. Constants that were defined before it loaded stay, like a gem's class the directory reopens

### Changed

- Autoload the constants a file uses, like `Tag.new`, from the files that define them, looked up as Ruby looks them up. A module only defined as a module is made early so its constants can autoload. Requires Lowkey 0.7.7

## 0.7.3

### Changed

- Evaluate an RBX file from the parse mapload made rather than parsing it again. Render methods are wrapped in a copy of its lines so the cached parse stays as the file is

## 0.7.2

### Fixed

- Run each Ruby file once so files also reached by `require_relative` or autoload don't redefine their constants

## 0.7.0

### Changed

- Change API to `dirload()` global method

## 0.6.0

### Added

- Support markdown files

## 0.5.0

### Added

- Raise error when template unsupported

### Changed

- Rename `load_template` to `build_template`

## 0.4.0

### Added

- Support templates
- Integrate with Antlers and LowNode

## 0.3.0

### Added

- Autoload files via `dirload()`

## 0.2.0

### Added

- RBX support

## 0.1.0

### Added

- Add `load` class method
