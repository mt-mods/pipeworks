# Item tags

*Based on [a comment by slavaz](https://github.com/mt-mods/pipeworks/pull/107#issuecomment-1925943467), updated to match the merged version.*

The main idea is to assign tags to a stack of items in a tube, and to make routing decisions based on those tags. It doesn't matter what the item is, only which tags it has.

Tags are assigned by filter-injectors (as they are a kind of entrance into the tubes) and by Lua controlled tubes. They can be used for routing by Lua controlled tubes and by the Tag Sorting Pneumatic Tube Segment, which works like the usual sorting tube, but operates on item tags instead of items.

## Common rules for tags

- Multiple tags are separated by commas.
- All whitespace in tags is removed, so `My Tag` becomes `MyTag`.
- Empty tags are skipped.
- The maximum length of a tag is 32 (can be changed with the `pipeworks_max_item_tag_length` setting). Longer tags are cut off.
- An item can have at most 16 tags (can be changed with the `pipeworks_max_item_tags` setting).

## Tag Sorting Pneumatic Tube Segment

You can specify multiple tags for each direction, separated by commas. An item matches a direction if it has any of the tags listed there.

To match items without any tags, use the special tag `<none>`.

For example, `ToFurnace, <none>  , ToStorage,,  My Tag` will be processed as this list:

- `ToFurnace`
- `<none>`
- `ToStorage`
- `MyTag`

Items that don't match any direction go to the enabled directions with no tags specified, like in the usual sorting tube.

## Filter-Injectors

Tags entered in the "Item Tags" field are assigned to all items the injector pushes out.

## Digiline Filter-Injector

A Luacontroller can send a message to the injector with the tag to assign to the pushed items:

```lua
digiline_send("MyInjector", {
	name = "default:dirt",
	count = 99,
	tag = "SomeTag",
})
```

Use `tags` instead of `tag` to assign multiple tags, for example `tags = {"a", "b"}`.

If the injector already has tags in its settings, the tags in the message replace them for that message. If the message has no tags, the ones in the settings are used. If neither has any, no tags are assigned.

See [Digilines](../digilines/) for the other fields.

## Lua controlled tubes

The tags of an item are available as a list in `event.tags`. To change them, return a table with the exit `side` and the new `tags` (or a single `tag`):

```lua
if event.type == "item" then
	if event.tags[1] == "SomeTag" then
		return "blue" -- tags are kept
	end
	return {side = "red", tags = {"MyTag"}}
end
```
