# frozen_string_literal: true

require 'lowkey'
require_relative 'adapter'
require_relative '../loader'

def top_level_binding
  binding
end

module Dirload
  class RBXAdapter < Adapter
    EXTENSIONS = ['rbx'].freeze

    def mapload(file_path:)
      Lowkey.load(file_path)
    end

    def preload(file_path:)
      Loader.add_autoloads(file_proxy: Lowkey[file_path])
    end

    def evaluate(file_path:)
      # 1. "File Load" phase.
      # Wraps a copy of the file's lines so the file proxy mapload cached stays as the file is.
      file_proxy = Lowkey[file_path] || Lowkey.load(file_path)
      lines = file_proxy.lines.dup
      templates = wrap_render_methods(file_proxy:, lines:)

      # 2. "Class Load" phase.
      # Not a security risk because "eval" is equivalent to "load" or "require_relative" in this context.
      eval(lines.join, top_level_binding, file_proxy.file_path, 0) # rubocop:disable Security/Eval

      # 3. "Runtime" phase (before low nodes are rendered).
      # Templates only exist when there's a template engine and the template contains template syntax.
      templates.each do |namespace, method_template|
        klass = Object.const_get(namespace)
        method, template = method_template
        # TODO: If params contain "**props" or similar then send that, so that LowNode can replicate it.
        params = method.params.map(&:name)

        next unless supports_templates?(klass) || raise(UnsupportedTemplate, "Template for '#{namespace}' identified but not implemented")

        klass.build_template(template:, params:, engine: Dirload.template_engine, namespace:)
      end
    end

    private

    def supports_templates?(klass)
      klass.respond_to?(:render) && klass.respond_to?(:template) && klass.respond_to?(:build_template)
    end

    def wrap_render_methods(file_proxy:, lines:)
      # GOAL: Templates could be organised by method and template rendering engine.
      templates = {}

      file_proxy.definitions.each_value do |class_proxy|
        render_method = class_proxy.respond_to?(:instance_methods) ? class_proxy.instance_methods[:render] : nil

        next unless render_method

        render_method_body = render_method.body.export

        if Dirload.template_engine && ['{', '<{'].any? { |needle| render_method_body.include?(needle) }
          templates[class_proxy.namespace] = [render_method, render_method_body]
        end

        # Intended to target HTML or Antlers tags. Use HEREDOC "<<~" in a plain Ruby (".rb") file, not RBX.
        wrap_lines(lines:, body: render_method.body) if render_method_body.strip.start_with?('<')
      end

      templates
    end

    def wrap_lines(lines:, body:)
      lines[body.start_index] = lines[body.start_index].sub(/\A(\s*)/, '\\1%q{')
      lines[body.end_index] += '}'
    end
  end
end
