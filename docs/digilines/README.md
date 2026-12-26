# Digilines

*Based on [a comment by TheEt1234](https://github.com/mt-mods/pipeworks/issues/132#issuecomment-2283657485).*

Note: pipeworks doesn't limit how fast you can send messages to its nodes, but you should still be careful about sending hundreds of digiline messages per second to a pipeworks node. Only do it for a short time.

## Deployer, Dispenser, Node Breaker

- Sending `"activate"` to their channel will activate them.
- Sending `"activate<slot>"` (for example `"activate1"`) will activate them using the specified slot.
- The same can be done in table form: `{command = "activate"}` or `{command = "activate", slot = 1}`.
- There is no limit on how many messages you can send per second.

## Teleporting Pneumatic Tube Segment

- Sending a string to its digiline channel will set the tube's teleport channel to that string (for example, `"foo"` sets the teleport channel to `foo`).
- Sending a table in the format `{channel = "any string", can_receive = true/false}` will set the channel and the receive toggle. Both fields are optional.

## Autocrafter

- Sending `"get_recipe"` will make the autocrafter send back a table containing:

```lua
{
	recipe = <the recipe>, -- a nested table (3 rows of 3 items)
	result = {
		name = <the name of the craft output>,
		count = <the amount>,
	},
}
```

- Sending `"on"` will turn the autocrafter on, and `"off"` will turn it off.
- Sending `"single"` while the autocrafter is off will queue a single craft. There is no limit on how fast you can send this, but queued crafts run at the autocrafter's normal speed.
- Sending a nested table with 3 rows and columns, in the same format as the `recipe` returned by `"get_recipe"`, will set the autocrafter's recipe.

## Digiline Detecting Pneumatic Tube Segment

- When an item passes through, the tube sends the itemstack in table form on its channel.

## Digiline Filter-Injector

- Sending an itemstring will push out one of the specified item. (example: sending `"default:dirt"` will push out 1 dirt)
- Sending `"<itemstring> <count>"` will push out `<count>` of the specified item. (example: sending `"default:dirt 99"` will push out 99 dirt)
- Sending a table gives more control:

```lua
{
	slotseq = "priority", -- can be "priority", "random" or "rotation"
	exmatch = true, -- turns exact matching on/off
	slotseq_index = 1, -- can only be 1 or nil, setting it to 1 resets the rotation position
	tag = "any_tag", -- sets the tag of the pushed items
	tags = {"a", "b"}, -- same, but for multiple tags. Takes priority over the tag field
	nofire = true, -- if set, settings are changed but no items are pushed

	-- All of these are filters:
	name = "default:dirt",
	group = "soil",
	count = 99,
	wear = 0, -- or a range: {min, max}, where max is exclusive
	metadata = "", -- must be a string

	-- This is a way to use multiple filters.
	-- If any of name/group/count/wear/metadata are present above, these are ignored.
	[1] = {
		name = "default:dirt",
		group = "soil",
		count = 99,
		wear = 0,
		metadata = "",
	},
	[2] = "default:cobble 10", -- itemstrings also work here
}
```

See [Item tags](../tags/) for more about tags.

### Examples

Pushing out 99 dirt:

```lua
{
	name = "default:dirt",
	count = 99,
}
```

Pushing out 99 of anything:

```lua
{count = 99}
```
