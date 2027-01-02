# frozen_string_literal: true

Gem::Specification.new do |spec|
  spec.name = "example-buttons"
  spec.version = "0.1.0"
  spec.authors = ["uproad"]
  spec.summary = "A library gem that depends on another library gem, for the specs of bareruby."
  spec.required_ruby_version = ">= 4.0"
  spec.metadata["bareruby_library"] = "Example::Buttons::Plugin"
  spec.metadata["rubygems_mfa_required"] = "true"
  spec.files = Dir.glob("{lib,library}/**/*.rb", base: __dir__)

  spec.add_dependency "bareruby"
  spec.add_dependency "example-devices"
end
