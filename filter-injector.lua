local S = core.get_translator("pipeworks")
local fs_helpers = pipeworks.fs_helpers
local use_tags = pipeworks.enable_item_tags

local function set_filter_infotext(data, meta)
	local infotext = S("@1 Filter-Injector", data.wise_desc)
	if meta:get_int("slotseq_mode") == 2 then
		infotext = infotext .. " "..S("(slot #@1 next)", meta:get_int("slotseq_index"))
	end
	meta:set_string("infotext", infotext)
end

local slotseq_modes = {
	S("Mode: Priority"), S("Mode: Random"), S("Mode: Round-Robin")
}
local function set_filter_formspec(data, meta)
	local formspec
	if data.digiline then
		formspec = table.concat({
			fs_helpers.prepends(10.25, use_tags and 4 or 2.75),
			fs_helpers.node_label("pipeworks:"..data.name),
			fs_helpers.field(0.25, 1.75, 5.5, "channel", S("Digiline Channel")),
			fs_helpers.cycling_button(meta, "button[6,1.75;4,0.75", "slotseq_mode", slotseq_modes),
			use_tags and fs_helpers.field(0.25, 3, 5.5, "item_tags", S("Item Tags")) or nil,
		})
	else
		formspec = table.concat({
			fs_helpers.prepends(10.25, 10.5),
			fs_helpers.node_label("pipeworks:"..data.name),
			fs_helpers.inv_list(0.25, 1.5, 8, 2, "main", S("Filtered items")),
			fs_helpers.cycling_button(meta, "button[0.25,4.25;4,0.75", "slotseq_mode", slotseq_modes),
			use_tags and fs_helpers.field(4.5, 4.25, 5.5, "item_tags", S("Item Tags")) or nil,
			fs_helpers.player_inv(0.25, 5.5),
		})
	end
	if data.stackwise then
		formspec = table.concat({formspec,
			fs_helpers.toggle_button(6, 0.45, meta, "exmatch_mode"),
			"label[7.1,0.75;"..S("Exact match").."]",
		})
	end
	meta:set_string("formspec", formspec)
end

local filter_template_name = "pipeworks:filter_template"
local filter_template_form_name = "pipeworks:configure_filter_template"
local filter_mode_key = "pipeworks:filter_mode"
local filter_list_key = "pipeworks:filter_list"
local filter_count_key = "pipeworks:filter_count"
local get_filter_template_formspec

do
	local margin = 0.25
	local textpadding = 0.25
	local padding = 0.25
	local basespec = table.concat({
		fs_helpers.prepends(margin + 8 + margin,  margin + textpadding + 0.75 + padding + textpadding + 0.75 + margin)
	})
	local filter_modes = {
		S("Mode: Deny list"), S("Mode: Allow list")
	}
	get_filter_template_formspec = function(meta)
		return table.concat({
			basespec,
			fs_helpers.field_meta(meta,
				margin,
				textpadding + margin,
				8,
				filter_list_key,
				S("Filtered item list")
			),
			fs_helpers.field_meta(meta,
				margin,
				margin + textpadding + 0.75 + padding + textpadding,
				4 - padding,
				filter_count_key,
				S("Count")
			),
			fs_helpers.cycling_button(meta, "button[4.25,1.75;4,0.75", filter_mode_key, filter_modes)
		})
	end
end

local process_filter_template_fields = function(stack, player, fields)
	local meta = stack:get_meta()
	fs_helpers.on_receive_fields_meta(meta, fields)
	local list_input = fields[filter_list_key]
	if list_input then
		meta:set_string(filter_list_key, list_input)
	end
	local count_input = tonumber(fields[filter_count_key])
	if count_input then
		meta:set_int(filter_count_key, count_input)
	end
	if not fields.quit then core.show_formspec(player:get_player_name(), filter_template_form_name, get_filter_template_formspec(meta)) end
end

core.register_on_player_receive_fields(function(player, formname, fields)
	if formname == filter_template_form_name then
		local stack = player:get_wielded_item()
		if stack:get_name() ~= filter_template_name then return end
		process_filter_template_fields(stack, player, fields)
		player:set_wielded_item(stack, true)
	end
end)

core.register_craftitem(filter_template_name, {
	description = S("Filter Template"),
	stack_max = 1,
	inventory_image = "pipeworks_filter_template.png",
	on_use = function(itemstack, user)
		core.show_formspec(user:get_player_name(), filter_template_form_name, get_filter_template_formspec(itemstack:get_meta()))
	end,
})

-- Nodes that need a different input inventory than the one in their definition
local input_special_cases = {
	["technic:mv_electric_furnace"] = "dst",
	["technic:mv_electric_furnace_active"] = "dst",
	["technic:mv_alloy_furnace"] = "dst",
	["technic:mv_alloy_furnace_active"] = "dst",
	["technic:mv_centrifuge"] = "dst",
	["technic:mv_centrifuge_active"] = "dst",
	["technic:mv_compressor"] = "dst",
	["technic:mv_compressor_active"] = "dst",
	["technic:mv_extractor"] = "dst",
	["technic:mv_extractor_active"] = "dst",
	["technic:mv_grinder"] = "dst",
	["technic:mv_grinder_active"] = "dst",
	["technic:tool_workshop"] = "src",
	["technic:mv_freezer"] = "dst",
	["technic:mv_freezer_active"] = "dst",
	["technic:hv_electric_furnace"] = "dst",
	["technic:hv_electric_furnace_active"] = "dst",
	["technic:hv_compressor"] = "dst",
	["technic:hv_compressor_active"] = "dst",
	["technic:hv_grinder"] = "dst",
	["technic:hv_grinder_active"] = "dst"
}

local function punch_filter(data, filtpos, filtnode, msg)
	local filtmeta = core.get_meta(filtpos)
	local filtinv = filtmeta:get_inventory()
	local owner = filtmeta:get_string("owner")
	local fakeplayer = fakelib.create_player(owner)
	local dir = pipeworks.facedir_to_right_dir(filtnode.param2)
	local frompos = vector.subtract(filtpos, dir)
	local fromnode = core.get_node(frompos)
	if not fromnode then return end
	local fromdef = core.registered_nodes[fromnode.name]
	if not fromdef or not fromdef.tube then return end
	local fromtube = fromdef.tube

	-- make sure there's something appropriate to inject the item into
	local topos = vector.add(filtpos, dir)
	local tonode = core.get_node(topos)
	local todef = core.registered_nodes[tonode.name]

	if not todef
	  or not (core.get_item_group(tonode.name, "tube") == 1
			  or core.get_item_group(tonode.name, "tubedevice") == 1
			  or core.get_item_group(tonode.name, "tubedevice_receiver") == 1) then
		return
	end

	local input_inventory = input_special_cases[fromnode.name] or fromtube.input_inventory
	if not input_inventory then return end

	local slotseq_mode
	local exmatch_mode

	local item_tags = pipeworks.sanitize_tags(filtmeta:get_string("item_tags"))
	local filters = {}
	if data.digiline then
		local function add_filter(names, group, count, wear, metadata, invert)
			if invert == nil then invert = false end
			table.insert(filters, {names = names, group = group, count = tonumber(count), wear = wear, metadata = metadata, invert = invert})
		end

		local function add_itemstring_filter(filter)
			local filterstack = ItemStack(filter)
			local filternames = {[filterstack:get_name()] = true}
			local filtercount = filterstack:get_count()
			local filterwear = string.match(filter, "%S*:%S*%s%d%s(%d)") and filterstack:get_wear()
			local filtermetadata = string.match(filter, "%S*:%S*%s%d%s%d(%s.*)") and filterstack:get_meta():get_string("")

			add_filter(filternames, nil, filtercount, filterwear, filtermetadata)
		end

		local t_msg = type(msg)
		if t_msg == "table" then
			local slotseq = msg.slotseq
			local t_slotseq = type(slotseq)
			if t_slotseq == "number" and slotseq >= 0 and slotseq <= 2 then
				slotseq_mode = slotseq
			elseif t_slotseq == "string" then
				slotseq = string.lower(slotseq)
				if slotseq == "priority" then
					slotseq_mode = 0
				elseif slotseq == "random" then
					slotseq_mode = 1
				elseif slotseq == "rotation" then
					slotseq_mode = 2
				end
			end

			local exmatch = msg.exmatch
			local t_exmatch = type(exmatch)
			if t_exmatch == "number" and (exmatch == 0 or exmatch == 1) then
				exmatch_mode = exmatch
			elseif t_exmatch == "boolean" then
				exmatch_mode = exmatch and 1 or 0
			end

			local slotseq_index = msg.slotseq_index
			if type(slotseq_index) == "number" then
				-- This should allow any valid index, but I'm not completely sure what
				-- constitutes a valid index, so I'm only allowing resetting it to 1.
				if slotseq_index == 1 then
					filtmeta:set_int("slotseq_index", slotseq_index)
					set_filter_infotext(data, filtmeta)
				end
			end

			if slotseq_mode ~= nil then
				filtmeta:set_int("slotseq_mode", slotseq_mode)
			end

			if exmatch_mode ~= nil then
				filtmeta:set_int("exmatch_mode", exmatch_mode)
			end

			if slotseq_mode ~= nil or exmatch_mode ~= nil then
				set_filter_formspec(data, filtmeta)
			end

			if use_tags then
				if type(msg.tags) == "table" or type(msg.tags) == "string" then
					item_tags = pipeworks.sanitize_tags(msg.tags)
				elseif type(msg.tag) == "string" then
					item_tags = pipeworks.sanitize_tags({msg.tag})
				end
			end

			if msg.nofire then
				return
			end

			if msg.names or msg.group or msg.count or msg.wear or msg.metadata or msg.name then
				local names
				if msg.name then
					names = {[msg.name] = true}
				else
					names = msg.names
				end
				add_filter(names, msg.group, msg.count, msg.wear, msg.metadata)
			else
				for _, filter in ipairs(msg) do
					local t_filter = type(filter)
					if t_filter == "table" then
						if filter.name or filter.group or filter.count or filter.wear or filter.metadata then
							add_filter(filter.name, filter.group, filter.count, filter.wear, filter.metadata)
						end
					elseif t_filter == "string" then
						add_itemstring_filter(filter)
					end
				end
			end
		elseif t_msg == "string" then
			add_itemstring_filter(msg)
		end
	else
		for _, filterstack in ipairs(filtinv:get_list("main")) do
			local filtername = filterstack:get_name()
			if filtername == filter_template_name then
				local meta = filterstack:get_meta()
				local raw_list = meta:get_string(filter_list_key)
				local list = raw_list:split(",")
				local set = {}
				for _, v in ipairs(list) do
					set[v:trim()] = true
				end
				local filtercount = meta:get_int(filter_count_key)
				table.insert(filters, {
					names = set,
					count = filtercount,
					invert = meta:get_int(filter_mode_key) == 1
				})
			elseif filtername ~= "" then
				local filtercount = filterstack:get_count()
				table.insert(filters, {names = {[filtername] = true}, count = filtercount, invert = false})
			end
		end
	end
	if #filters == 0 then
		table.insert(filters, "")
	end

	if slotseq_mode == nil then
		slotseq_mode = filtmeta:get_int("slotseq_mode")
	end

	if exmatch_mode == nil then
		exmatch_mode = filtmeta:get_int("exmatch_mode")
	end

	local frominv
	if fromtube.return_input_invref then
		frominv = fromtube.return_input_invref(frompos, fromnode, dir, owner)
		if not frominv then
			return
		end
	else
		local frommeta = core.get_meta(frompos)
		frominv = frommeta:get_inventory()
	end
	if fromtube.before_filter then
		fromtube.before_filter(frompos)
	end

	local fromlist, fromlist_name

	local function grabAndFire(frominvname, filterfor)
		local sposes = {}
		if not frominvname then return end
		if not fromlist or fromlist_name ~= frominvname then
			fromlist = frominv:get_list(frominvname)
			fromlist_name = frominvname
		end
		if not fromlist then return end
		for spos,stack in ipairs(fromlist) do
			local matches
			if filterfor == "" then
				matches = stack:get_name() ~= ""
			else
				local fnames = filterfor.names
				local blacklist = filterfor.invert
				local fgroup = filterfor.group
				local fwear = filterfor.wear
				local fmetadata = filterfor.metadata
				matches = (not fnames                                           -- If there's a name filter,
				           or (not fnames[stack:get_name()]) ~= (not blacklist))--  it must match.

				          and (not fgroup                                        -- If there's a group filter,
				               or (type(fgroup) == "string"                      --  it must be a string
				                   and core.get_item_group(                  --  and it must match.
				                                stack:get_name(), fgroup) ~= 0))

				          and (not fwear                                         -- If there's a wear filter:
				               or (type(fwear) == "number"                       --  If it's a number,
				                   and stack:get_wear() == fwear)                --   it must match.
				               or (type(fwear) == "table"                        --  If it's a table:
				                   and (not fwear[1]                             --   If there's a lower bound,
				                        or (type(fwear[1]) == "number"           --    it must be a number
				                            and fwear[1] <= stack:get_wear()))   --    and it must be <= the actual wear.
				                   and (not fwear[2]                             --   If there's an upper bound
				                        or (type(fwear[2]) == "number"           --    it must be a number
				                            and stack:get_wear() < fwear[2]))))  --    and it must be > the actual wear.
				                                                                 --  If the wear filter is of any other type, fail.

				          and (not fmetadata                                     -- If there's a metadata filter,
				               or (type(fmetadata) == "string"                   --  it must be a string
				                   and stack:get_meta():get_string("") == fmetadata))       --  and it must match.
			end
			if matches then
				table.insert(sposes, spos)
			end
		end
		if #sposes == 0 then return false end
		fromlist = nil
		if slotseq_mode == 1 then
			for i = #sposes, 2, -1 do
				local j = math.random(i)
				local t = sposes[j]
				sposes[j] = sposes[i]
				sposes[i] = t
			end
		elseif slotseq_mode == 2 then
			local headpos = filtmeta:get_int("slotseq_index")
			table.sort(sposes, function (a, b)
				if a >= headpos then
					if b < headpos then return true end
				else
					if b >= headpos then return false end
				end
				return a < b
			end)
		end
		local available_items = {}
		local available_count = 0
		for _, spos in ipairs(sposes) do
			local stack = frominv:get_stack(frominvname, spos)
			local doRemove = stack:get_count()
			if fromtube.can_remove then
				doRemove = fromtube.can_remove(frompos, fromnode, stack, dir, frominvname, spos)
			elseif fromdef.allow_metadata_inventory_take then
				doRemove = fromdef.allow_metadata_inventory_take(frompos, frominvname, spos, stack, fakeplayer)
			end
			-- stupid lack of continue statements grumble
			if doRemove > 0 then
				if slotseq_mode == 2 then
					local nextpos = spos + 1
					if nextpos > frominv:get_size(frominvname) then
						nextpos = 1
					end
					filtmeta:set_int("slotseq_index", nextpos)
					set_filter_infotext(data, filtmeta)
				end
				local count
				if data.stackwise then
					count = math.min(stack:get_count(), doRemove)
					if filterfor.count and (filterfor.count > 1 or data.digiline) then
						count = math.min(filterfor.count - available_count, count)
					end
					table.insert(available_items, {spos = spos, count = count})
					available_count = available_count + count
					if not filterfor.count or available_count >= filterfor.count then
						break
					end
				else
					table.insert(available_items, {spos = spos, count = 1})
					available_count = 1
					break  -- only one item allowed so ignore other stacks
				end
			end
		end
		if available_count == 0 or (exmatch_mode ~= 0 and filterfor.count and available_count < filterfor.count) then
			return false -- not enough, fail
		end
		local taken_stacks = {}
		for _,item in ipairs(available_items) do
			local stack = frominv:get_stack(frominvname, item.spos)
			local taken
			if fromtube.remove_items then
				taken = fromtube.remove_items(frompos, fromnode, stack, dir, item.count, frominvname, item.spos)
			else
				taken = stack:take_item(item.count)
				frominv:set_stack(frominvname, item.spos, stack)
				if fromdef.on_metadata_inventory_take then
					fromdef.on_metadata_inventory_take(frompos, frominvname, item.spos, taken, fakeplayer)
				end
			end
			if not taken:is_empty() then
				table.insert(taken_stacks, taken)
			end
		end
		if #taken_stacks > 1 then
			-- merge stacks if possible to reduce items in tubes
			local merged = {}
			for _,a in ipairs(taken_stacks) do
				for _,b in ipairs(merged) do
					a = b:add_item(a)
				end
				if not a:is_empty() then
					table.insert(merged, a)
				end
			end
			taken_stacks = merged
		end
		for _,stack in ipairs(taken_stacks) do
			local pos = vector.add(frompos, vector.multiply(dir, 1.4))
			local start_pos = vector.add(frompos, dir)
			pipeworks.tube_inject_item(pos, start_pos, dir, stack, fakeplayer:get_player_name(), item_tags)
		end
		return true
	end

	for _, frominvname in ipairs(type(input_inventory) == "table" and input_inventory or {input_inventory}) do
		local done = false
		for _, filterfor in ipairs(filters) do
			if grabAndFire(frominvname, filterfor) then
				done = true
				break
			end
		end
		if done then break end
	end
	if fromtube.after_filter then
		fromtube.after_filter(frompos)
	end
end

for _, data in ipairs({
	{
		name = "filter",
		wise_desc = S("Itemwise"),
		stackwise = false,
	},
	{
		name = "mese_filter",
		wise_desc = S("Stackwise"),
		stackwise = true,
	},
	{ -- register even if no digilines
		name = "digiline_filter",
		wise_desc = S("Digiline"),
		stackwise = true,
		digiline = true,
	},
}) do
	local nodedef = {
		description = S("@1 Filter-Injector", data.wise_desc),
		tiles = {
			"pipeworks_"..data.name.."_top.png",
			"pipeworks_"..data.name.."_top.png",
			"pipeworks_"..data.name.."_output.png",
			"pipeworks_"..data.name.."_input.png",
			"pipeworks_"..data.name.."_side.png",
			"pipeworks_"..data.name.."_top.png",
		},
		paramtype2 = "facedir",
		groups = {snappy = 2, choppy = 2, oddly_breakable_by_hand = 2, mesecon = 2, axey=1, handy=1, pickaxey=1},
		is_ground_content = false,
		_mcl_hardness=0.8,
		legacy_facedir_simple = true,
		_sound_def = {
			key = "node_sound_wood_defaults",
		},
		on_construct = function(pos)
			local meta = core.get_meta(pos)
			set_filter_formspec(data, meta)
			set_filter_infotext(data, meta)
			local inv = meta:get_inventory()
			inv:set_size("main", 8*2)
		end,
		after_place_node = function (pos, placer)
			core.get_meta(pos):set_string("owner", placer:get_player_name())
			pipeworks.after_place(pos)
		end,
		after_dig_node = pipeworks.after_dig,
		on_rotate = pipeworks.on_rotate,
		allow_metadata_inventory_put = function(pos, _listname, index, stack, player)
			if not pipeworks.may_configure(pos, player) then
				return 0
			end
			local inv = core.get_meta(pos):get_inventory()
			inv:set_stack("main", index, stack)
			return 0
		end,
		allow_metadata_inventory_take = function(pos, _listname, index, stack, player)
			if not pipeworks.may_configure(pos, player) then
				return 0
			end
			local inv = core.get_meta(pos):get_inventory()
			local fake_stack = inv:get_stack("main", index)
			fake_stack:take_item(stack:get_count())
			inv:set_stack("main", index, fake_stack)
			return 0
		end,
		allow_metadata_inventory_move = function(pos, _from_list, _from_index, _to_list, _to_index, count, player)
			if not pipeworks.may_configure(pos, player) then return 0 end
			return count
		end,
		tube = {connect_sides = {right = 1}},
		_update_formspec = function(pos)
			set_filter_formspec(data, core.get_meta(pos))
		end,
	}

	if data.digiline then
		nodedef.groups.mesecon = nil
		if not core.get_modpath("digilines") then
			nodedef.groups.not_in_creative_inventory = 1
		end

		nodedef.on_receive_fields = function(pos, _formname, fields, sender)
			if (fields.quit and not fields.key_enter_field)
			or not pipeworks.may_configure(pos, sender) then
				return
			end

			fs_helpers.on_receive_fields(pos, fields)

			if fields.channel and (fields.key_enter_field == "channel" or fields.set_channel) then
				core.get_meta(pos):set_string("channel", fields.channel)
			end

			local meta = core.get_meta(pos)
			if use_tags and fields.item_tags and (fields.key_enter_field == "item_tags" or fields.set_item_tags) then
				local tags = pipeworks.sanitize_tags(fields.item_tags)
				meta:set_string("item_tags", table.concat(tags, ","))
			end
			--meta:set_int("slotseq_index", 1)
			set_filter_formspec(data, meta)
			set_filter_infotext(data, meta)
		end
		nodedef.digilines = {
			effector = {
				action = function(pos, node, channel, msg)
					local meta = core.get_meta(pos)
					local setchan = meta:get_string("channel")
					if setchan ~= channel then return end

					punch_filter(data, pos, node, msg)
				end,
			},
		}
	else
		nodedef.on_receive_fields = function(pos, _formname, fields, sender)
			if not pipeworks.may_configure(pos, sender) then return end
			fs_helpers.on_receive_fields(pos, fields)
			local meta = core.get_meta(pos)
			meta:set_int("slotseq_index", 1)
			if use_tags and fields.item_tags and (fields.key_enter_field == "item_tags" or fields.set_item_tags) then
				local tags = pipeworks.sanitize_tags(fields.item_tags)
				meta:set_string("item_tags", table.concat(tags, ","))
			end
			set_filter_formspec(data, meta)
			set_filter_infotext(data, meta)
		end
		nodedef.mesecons = {
			effector = {
				action_on = function(pos, node)
					punch_filter(data, pos, node)
				end,
			},
		}
		nodedef.on_punch = function (pos, node, _puncher)
			punch_filter(data, pos, node)
		end
		nodedef._mcl_redstone = {
			connects_to = function(_node, _dir)
				return true
			end,
			update = function(pos, node)
				if mcl_redstone.get_power(pos) ~= 0 then
					punch_filter(data, pos, node)
				end
			end,
		}
	end



	core.register_node("pipeworks:"..data.name, nodedef)
	pipeworks.ui_cat_tube_list[#pipeworks.ui_cat_tube_list+1] = "pipeworks:"..data.name
end

--[[
In the past the filter-injectors had real items in their inventories. This code
puts them to the input to the filter-injector if possible. Else the items are
dropped.
]]
local function put_to_inputinv(pos, node, filtmeta, list)
	local dir = pipeworks.facedir_to_right_dir(node.param2)
	local frompos = vector.subtract(pos, dir)
	local fromnode = core.get_node(frompos)
	local fromdef = core.registered_nodes[fromnode.name]
	if not (fromdef and fromdef.tube) then
		return
	end

	local fromtube = fromdef.tube
	local frominv
	if fromtube.return_input_invref then
		local owner = filtmeta:get_string("owner")
		frominv = fromtube.return_input_invref(frompos, fromnode, dir, owner)
		if not frominv then
			return
		end
	else
		frominv = core.get_meta(frompos):get_inventory()
	end
	local listname = type(fromtube.input_inventory) == "table" and
			fromtube.input_inventory[1] or fromtube.input_inventory
	if not listname then
		return
	end

	for i = 1, #list do
		local item = list[i]
		if not item:is_empty() then
			local leftover = frominv:add_item(listname, item)
			if not leftover:is_empty() then
				core.add_item(pos, leftover)
			end
		end
	end
	return true
end
core.register_lbm({
	label = "Give back items of old filters that had real inventories",
	name = "pipeworks:give_back_old_filter_items",
	nodenames = {"pipeworks:filter", "pipeworks:mese_filter"},
	run_at_every_load = false,
	action = function(pos, node)
		local meta = core.get_meta(pos)
		local list = meta:get_inventory():get_list("main")
		if not list then
			return
		end

		if put_to_inputinv(pos, node, meta, list) then
			return
		end

		pos.y = pos.y + 1
		for i = 1, #list do
			local item = list[i]
			if not item:is_empty() then
				core.add_item(pos, item)
			end
		end
	end,
})

