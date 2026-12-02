# frozen_string_literal: true

require_relative 'adapters/markdown_adapter'
require_relative 'adapters/rbx_adapter'
require_relative 'adapters/ruby_adapter'
require_relative 'loader'
require_relative 'metadata'
require_relative 'unloader'

module Dirload
  module_function

  class UnsupportedFileType < StandardError; end
  class UnsupportedTemplate < StandardError; end

  ADAPTERS = [MarkdownAdapter.new, RBXAdapter.new, RubyAdapter.new].freeze

  Config = Struct.new(:template_engine)

  def config
    @config ||= Config.new(nil)
  end

  def configure
    yield(config)
  end

  # The engine that RBX templates are built with. Defaults to Antlers when another gem (such as LowNode) requires it.
  def template_engine
    config.template_engine || (Antlers if defined?(Antlers))
  end

  module KernelMethods
    def dirload(path, pwd = Dir.pwd, error: false) # rubocop:disable Metrics/AbcSize
      absolute_path = File.expand_path(path, pwd)

      return Dirload.file_load(file_path: absolute_path) unless File.directory?(absolute_path)

      loaded_paths = {}
      missed_paths = []
      file_types = {}

      Dirload.file_paths(absolute_path:).each do |file_path|
        if (adapter = Dirload.find_adapter(file_path:))
          loaded_paths[file_path] = adapter
        else
          missed_paths << adapter
        end

        file_types[Dirload.extension(file_path:)] ||= []
        file_types[Dirload.extension(file_path:)] << file_path
      end

      Dirload.step(:mapload, loaded_paths:)
      Unloader.track(path: absolute_path, loaded_paths:)
      Dirload.step(:preload, loaded_paths:)
      Dirload.evaluate(loaded_paths:)

      Metadata.new(loaded_paths:, missed_paths:, file_types:)
    end
  end

  # Removes the constants a directory defined and lets its Ruby files be required again, so it can be loaded again.
  def unload(path, pwd = Dir.pwd)
    Unloader.unload(path: File.expand_path(path, pwd))
  end

  def file_paths(absolute_path:)
    Dir["#{absolute_path}/**/*"].filter { !File.directory?(it) }
  end

  def file_load(file_path:)
    adapter = find_adapter(file_path:)

    raise(UnsupportedFileType, "Could not load #{file_path}") if adapter.nil?

    adapter.evaluate(file_path:)
  end

  # Evaluates each file after the RBX files it uses, as autoload only loads Ruby files.
  def evaluate(loaded_paths:)
    evaluated = Set.new
    loaded_paths.each_key { |file_path| evaluate_once(file_path:, loaded_paths:, evaluated:) }
  end

  def evaluate_once(file_path:, loaded_paths:, evaluated:)
    return unless evaluated.add?(file_path)

    Loader.rbx_paths(file_proxy: Lowkey[file_path]).each do |rbx_path|
      evaluate_once(file_path: rbx_path, loaded_paths:, evaluated:) if loaded_paths.key?(rbx_path)
    end
    loaded_paths[file_path].evaluate(file_path:)
  end

  def step(step, loaded_paths:)
    loaded_paths.each do |file_path, adapter|
      adapter&.send(step, file_path:)
    end
  end

  def find_adapter(file_path:)
    ADAPTERS.find { |adapter| adapter.class::EXTENSIONS.include?(extension(file_path:)) }
  end

  def extension(file_path:)
    File.extname(file_path).delete_prefix('.')
  end
end

Kernel.send(:include, Dirload::KernelMethods)
