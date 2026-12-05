# encoding: UTF-8
# Chiisa Coil - loader extension untuk SketchUp.
# Pasang berkas ini + folder chiisa_coil ke folder Plugins.

require 'sketchup.rb'
require 'extensions.rb'

module Chiisa
  module Coil
    PLUGIN_ROOT = File.dirname(__FILE__) unless defined?(PLUGIN_ROOT)

    unless file_loaded?(__FILE__)
      ext = SketchupExtension.new(
        'Chiisa Coil',
        File.join(PLUGIN_ROOT, 'chiisa_coil', 'main.rb')
      )
      ext.description = 'Generator helix garis dan coil kawat 3D ' \
                        '(pitch diameter, jarak pitch, lilitan, diameter kawat).'
      ext.version = '0.1.0'
      ext.creator = 'Chiisa'
      ext.copyright = '2026'
      Sketchup.register_extension(ext, true)
      file_loaded(__FILE__)
    end
  end
end
