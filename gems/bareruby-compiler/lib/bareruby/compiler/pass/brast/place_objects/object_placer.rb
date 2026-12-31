# frozen_string_literal: true

require_relative "../../../pass"
require_relative "environment_builder"
require_relative "export_check"
require_relative "holder_records"
require_relative "holding_places"
require_relative "loop_keepers"
require_relative "object_references"
require_relative "other_object_reads"
require_relative "placement_sites"
require_relative "region_holder_builder"
require_relative "region_passer"
require_relative "region_placer"
require_relative "running_raises"
require_relative "running_variables"
require_relative "stack_positions"
require_relative "unused_results"
require_relative "value_flows"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class PlaceObjects
          class ObjectPlacer
            def initialize(root)
              @root = root
              @running_raises = RunningRaises.new(root)
              RunningVariables.new(root).add
              EnvironmentBuilder.new(root).build
              @keepers = LoopKeepers.new
              @references = ObjectReferences.new(root)
              @places = HoldingPlaces.new(@references, @keepers, root)
              @holder_builder = RegionHolderBuilder.new(@references)
            end

            def place
              sites = PlacementSites.new(@root, @running_raises).collect
              flows = checked_flows(sites)
              passer = RegionPasser.new(sites, flows, @references, @keepers, @places).pass
              passer.add_region_parameters
              place_regions(sites, flows, passer)
              HolderRecords.new(@root, @references, passer.moved_objects).mark
            end

            private

            def place_regions(sites, flows, passer)
              placer = RegionPlacer.new(sites, flows, passer, @keepers, @holder_builder)
              placer.place
              StackPositions.new(@root, sites.calls + placer.packing).restore
              UnusedResults.new(sites, flows, placer.ended_results).clear
            end

            def checked_flows(sites)
              direct_flows = ValueFlows.new(sites, @running_raises, @references).find
              flows = direct_flows.find_with_closure_results
              ExportCheck.new(sites, flows, direct_flows, OtherObjectReads.new(sites, @keepers)).check
              flows
            end
          end
        end
      end
    end
  end
end
