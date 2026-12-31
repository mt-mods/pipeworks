if not pipeworks.enable_node_breaker then
	return
end

local function activate_breaker(pos)
	local node = core.get_node(pos)
	core.registered_nodes[node.name].mesecons.effector.action_on(pos, node)
end

-- Old node breakers can be missing the "main" inventory list
-- https://github.com/mt-mods/pipeworks/issues/24
mtt.register_with_area("node breaker without main inventory", {
	size = { x = 3, y = 3, z = 5 },
	emerged = true
}, function(pos1, _, callback)
	local breaker = vector.add(pos1, 1)
	-- param2 = 0 faces +z, so the node at -z gets dug
	local target = vector.offset(breaker, 0, 0, -1)
	local tube = vector.offset(breaker, 0, 0, 1)
	local chest = vector.offset(breaker, 0, 0, 2)
	core.set_node(breaker, { name = "pipeworks:nodebreaker_off", param2 = 0 })
	core.set_node(target, { name = "default:dirt" })
	core.set_node(tube, { name = "pipeworks:tube_1" })
	-- Tubes do not connect to the front of a chest, so face it away
	core.set_node(chest, { name = "default:chest", param2 = 2 })
	pipeworks.scan_for_tube_objects(tube)

	local inv = core.get_meta(breaker):get_inventory()
	inv:set_size("main", 0)
	inv:set_stack("pick", 1, "default:pick_steel")
	assert(inv:get_list("main") == nil)

	activate_breaker(breaker)

	assert(core.get_node(breaker).name == "pipeworks:nodebreaker_on")
	assert(core.get_node(target).name == "air")
	assert(inv:get_size("main") == 32)
	assert(inv:is_empty("main"))
	assert(inv:get_stack("pick", 1):get_name() == "default:pick_steel")

	-- The drop must be ejected into the chest, not lost
	local chest_inv = core.get_meta(chest):get_inventory()
	local function check()
		if chest_inv:contains_item("main", "default:dirt") then
			callback()
		else
			core.after(0.2, check)
		end
	end
	check()
end)

-- Removes the node breaker digging it
core.register_node(":pipeworks:test_breaker_remover", {
	description = "Node Breaker Remover (test only)",
	groups = { oddly_breakable_by_hand = 3, not_in_creative_inventory = 1 },
	on_dig = function(pos)
		core.remove_node(vector.offset(pos, 0, 0, 1))
	end,
})

mtt.register_with_area("node breaker removed by its own action", {
	size = { x = 3, y = 3, z = 3 },
	emerged = true
}, function(pos1, _, callback)
	local breaker = vector.add(pos1, 1)
	local target = vector.offset(breaker, 0, 0, -1)
	core.set_node(breaker, { name = "pipeworks:nodebreaker_off", param2 = 0 })
	core.set_node(target, { name = "pipeworks:test_breaker_remover" })

	activate_breaker(breaker)

	assert(core.get_node(breaker).name == "air")
	callback()
end)
