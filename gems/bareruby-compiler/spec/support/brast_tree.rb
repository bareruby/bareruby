# frozen_string_literal: true

module BrastTree
  def children(node, name)
    node.fetch(:blocks).fetch(name).fetch(:children)
  end

  def nodes_of_kind(node, kind)
    nodes = []
    nodes << node if node.fetch(:kind) == kind
    node.fetch(:blocks).each_key do |name|
      children(node, name).each { |child| nodes.concat(nodes_of_kind(child, kind)) }
    end
    nodes
  end

  def populated_blocks(node)
    node.fetch(:blocks).reject do |name, block|
      next false if name == :else_clause && node.fetch(:kind) == :begin

      block == { reachable: nil, children: [] }
    end
  end
end
