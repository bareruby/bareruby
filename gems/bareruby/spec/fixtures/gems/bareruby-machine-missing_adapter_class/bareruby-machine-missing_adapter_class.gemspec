# frozen_string_literal: true

Gem::Specification.new do |spec|
  spec.name = "bareruby-machine-missing_adapter_class"
  spec.version = "0.1.0"
  spec.authors = ["uproad"]
  spec.summary = "A machine gem without the class of its adapter, for the specs of bareruby."
  spec.required_ruby_version = ">= 4.0"
  spec.metadata["bareruby_machine"] = "BareRuby::Machine::MissingAdapterClass::Plugin"
  spec.metadata["rubygems_mfa_required"] = "true"
  spec.files = Dir.glob("lib/**/*.rb", base: __dir__)

  spec.add_dependency "bareruby"
end
