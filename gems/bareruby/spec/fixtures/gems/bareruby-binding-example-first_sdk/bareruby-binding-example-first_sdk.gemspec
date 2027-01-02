# frozen_string_literal: true

Gem::Specification.new do |spec|
  spec.name = "bareruby-binding-example-first_sdk"
  spec.version = "0.1.0"
  spec.authors = ["uproad"]
  spec.summary = "A binding gem for the specs of bareruby."
  spec.required_ruby_version = ">= 4.0"
  spec.metadata["bareruby_binding"] = "BareRuby::Binding::Example::FirstSDK::Plugin"
  spec.metadata["rubygems_mfa_required"] = "true"
  spec.files = Dir.glob("{core,lib,library}/**/*.rb", base: __dir__)

  spec.add_dependency "bareruby"
end
