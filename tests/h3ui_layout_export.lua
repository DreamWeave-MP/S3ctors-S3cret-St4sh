---@omw-context none

local StrFormat = string.format

local source = debug.getinfo(1, 'S').source
local root = source:match '^@(.+)/tests/h3ui_layout_export%.lua$' or '.'

package.path =
  StrFormat('%s/content/h3lp_yours3lf/?.lua;%s/tests/?.lua;%s', root, root, package.path)

local install = require 'support.openmw.init'

local standIn = install()
standIn.interfaces.H3UI = require 'scripts.h3.ui'

local ui = require 'openmw.ui'
local util = require 'openmw.util'

local H3UI = standIn.interfaces.H3UI
local decode = require 'support.json'
local encode = require 'scripts.h3.layout.encode'
local export = require 'scripts.h3.layout.export'
local validate = require 'scripts.h3.layout.validate'

local Type, Vector2 = ui.TYPE, util.vector2

local Conditions = {
  screen = { 1920, 1080 },
  textSize = { header = 18, normal = 16 },
  transparency = { chrome = 1, menu = 0.84 },
}

local function exported(layout) return export(layout, 'morrowind', Conditions) end
local function root(layout) return encode(validate(exported(layout)).root) end

local function assertRoot(layout, expected)
  local actual = root(layout)
  assert(actual == expected, StrFormat('expected %s\ngot %s', expected, actual))
end

local function assertFails(run, expected)
  local ok, problem = pcall(run)
  assert(not ok, StrFormat('did not fail: %s', expected))
  assert(problem == expected, StrFormat('expected %s\ngot %s', expected, tostring(problem)))
end

local function testEncoder()
  assert(encode {} == '[]')
  assert(encode { b = 1, a = { true, false } } == '{"a":[true,false],"b":1}')
  assert(encode 'a"b\\c\n\1\127/é' == [["a\"b\\c\n\u0001\u007f/é"]])

  -- Nine digits give a 32-bit float back; a whole number has no point; zero has no sign.
  assert(encode { 0.1, 100, -0.0, -1.5 } == '[0.1,100,0,-1.5]')
  assert(encode(Vector2(0.1, 0.2).x) == '0.100000001')
  assert(
    encode { 3.4028234663852886e38, 1.1754943508222875e-38, 1.401298464324817e-45 }
      == '[3.40282347e+38,1.17549435e-38,1.40129846e-45]'
  )
  assert(encode { 16777216, 1e9, 123456789 } == '[16777216,1e+09,123456789]')

  assertFails(function() encode(1 / 0) end, 'H3 UI cannot write a number that is not finite')
  assertFails(function() encode(0 / 0) end, 'H3 UI cannot write a number that is not finite')
  assertFails(function() encode(print) end, 'H3 UI cannot write a function as data')
  assertFails(function() encode { a = 1, [2.5] = 1 } end, 'H3 UI cannot write the key 2.5 as data')
  local loop = {}
  loop.loop = loop
  assertFails(function() encode(loop) end, 'H3 UI cannot write data that contains itself')
end

local function testEveryKindOfValueRoundTrips()
  local text = encode {
    list = { 1, 2.5, -3e-7 },
    nested = { empty = {}, flag = false, text = 'tab\there "quoted" \\ \1' },
  }
  assert(encode(decode(text)) == text, text)
end

local function testWidgetTypes()
  assertRoot({}, '{"type":"Widget"}')
  assertRoot({ type = Type.Container }, '{"type":"Container"}')
  assertRoot(
    { type = Type.Flex, props = { arrange = ui.ALIGNMENT.Center, gap = 4, horizontal = true } },
    '{"props":{"arrange":"Center","gap":4,"horizontal":true},"type":"Flex"}'
  )
  assertRoot(
    { type = Type.Text, props = { text = 'Hi', textColor = util.color.hex 'ff0000' } },
    '{"props":{"text":"Hi","textColor":[1,0,0,1]},"type":"Text"}'
  )
  assertRoot({
    type = Type.TextEdit,
    props = { textAlignV = ui.ALIGNMENT.End },
    events = { textChanged = function() end },
  }, '{"interactive":["textChanged"],"props":{"textAlignV":"End"},"type":"TextEdit"}')
  assertRoot(
    { type = Type.Image, props = { resource = H3UI.texture { path = 'white' }, tileH = true } },
    '{"props":{"resource":0,"tileH":true},"type":"Image"}'
  )
  assertRoot(
    {
      external = { grow = 1, stretch = 0.5 },
      layer = 'Windows',
      name = 'root',
      props = { padding = util.vector4(1, 2, 3, 4), relativeSize = Vector2(1, 0.5) },
      userData = { kept = 'out' },
    },
    '{"external":{"grow":1,"stretch":0.5},"layer":"Windows","name":"root","props":{"padding":[1,2,3,4],"relativeSize":[1,0.5]},"type":"Widget"}'
  )
end

local function testTexturesAreListedOnce()
  local function image(options)
    return { type = Type.Image, props = { resource = H3UI.texture(options) } }
  end
  local document = validate(exported {
    content = ui.content {
      image { path = 'b.dds' },
      image { path = 'a.dds', offset = Vector2(4, 0), size = Vector2(8, 8) },
      image { path = 'b.dds' },
    },
  })

  assert(
    encode(document.textures)
      == '[{"offset":[0,0],"path":"b.dds","size":[0,0]},{"offset":[4,0],"path":"a.dds","size":[8,8]}]'
  )
  local content = document.root.content
  assert(content[1].props.resource == 0 and content[2].props.resource == 1)
  assert(content[3].props.resource == 0)
end

local function testTemplatesAreFlattened()
  assertRoot(
    {
      template = {
        type = Type.Container,
        props = { alpha = 0.5, visible = false },
        content = ui.content { { external = { slot = true } } },
      },
      props = { visible = true },
      content = ui.content { { name = 'child' } },
    },
    '{"content":[{"name":"child","type":"Widget"}],"props":{"alpha":0.5,"visible":true},"template":[{"external":{"slot":true},"type":"Widget"}],"type":"Container"}'
  )
end

local function testNestedElementsAreInlined()
  local inner = ui.create { name = 'inner', layer = 'Windows' }
  assertRoot(
    { content = ui.content { inner, { name = 'plain' } } },
    '{"content":[{"element":true,"name":"inner","type":"Widget"},{"name":"plain","type":"Widget"}],"type":"Widget"}'
  )
  assertRoot(inner, '{"layer":"Windows","name":"inner","type":"Widget"}')
end

local function testCallbacksBecomeNames()
  local function handler() end
  assertRoot(
    { events = { mouseWheel = handler, focusGain = handler, mousePress = handler } },
    '{"interactive":["focusGain","mousePress","mouseWheel"],"type":"Widget"}'
  )
  assertRoot({ events = {} }, '{"type":"Widget"}')
end

local function testWhatCannotBeExported()
  local function refuses(layout, expected)
    assertFails(function() exported(layout) end, StrFormat('H3 UI layout %s', expected))
  end
  local function child(layout) return { content = ui.content { {}, layout } } end

  refuses(child { props = { text = 'x' } }, '/content/1: the engine reads no props text here')
  refuses({ external = { shrink = 1 } }, '/: the engine reads no external shrink here')
  refuses({ children = {} }, '/: the engine reads no layout key children')
  refuses({ template = { events = {} } }, '/: the engine reads no template key events')
  refuses({ events = { hover = print } }, '/: a Widget hears no event hover')
  refuses({ events = { textChanged = print } }, '/: a Widget hears no event textChanged')
  refuses({ type = Type.Window }, '/: unknown widget type LuaWindow')
  refuses({ name = 4 }, '/: a name must be a string')
  refuses(
    { type = Type.Text, template = { type = Type.Image } },
    '/: the layout and its template are of different types'
  )
  refuses({ props = { alpha = '1' } }, '/props/alpha: expected a finite number, got 1')
  refuses({ props = { alpha = 1 / 0 } }, '/props/alpha: expected a finite number, got inf')
  refuses({ props = { visible = 1 } }, '/props/visible: expected a boolean, got number')
  refuses({ type = Type.Flex, props = { align = 9 } }, '/props/align: unknown alignment 9')
  refuses(
    { type = Type.Image, props = { resource = ui.texture { path = 'white' } } },
    '/props/resource: this texture was not made with H3UI.texture, so what it was made from is unknown'
  )

  -- An engine object of the wrong kind, named as each runtime names it.
  local ok, problem = pcall(exported, { props = { size = util.color.rgb(1, 1, 1) } })
  assert(
    not ok and problem:find '^H3 UI layout /props/size: expected .*Vec.*, got .*Color$',
    problem
  )

  local loop = {}
  loop.content = { { content = { loop } } }
  refuses(loop, '/content/0/content/0: this layout contains itself')
end

local function testALayoutUsedTwiceIsWrittenTwice()
  local shared = { name = 'shared' }
  assertRoot(
    { content = ui.content { shared, shared } },
    '{"content":[{"name":"shared","type":"Widget"},{"name":"shared","type":"Widget"}],"type":"Widget"}'
  )
end

local function testThePublicCall()
  local document = validate(H3UI.exportLayout(H3UI.text { text = 'Hello' }))
  assert(document.theme == 'morrowind' and document.root.props.text == 'Hello')
  assert(
    encode(document.conditions)
      == '{"screen":[1920,1080],"textSize":{"header":18,"normal":16},"transparency":{"chrome":1,"menu":0.84}}'
  )
  assert(H3UI.encodeLayout(document) == encode(document))
end

-- One document the validator refuses for each of its rules.
local function testValidator()
  local function document(changes)
    local result = {
      conditions = decode(encode(Conditions)),
      h3ui_layout = 1,
      root = { type = 'Image', props = { resource = 0 } },
      textures = { { offset = { 0, 0 }, path = 'white', size = { 0, 0 } } },
      theme = 'morrowind',
    }
    for key, value in next, changes do
      result[key] = value
    end
    return result
  end
  validate(document {})

  local function refuses(changes, expected)
    assertFails(function() validate(document(changes)) end, StrFormat('H3 UI layout %s', expected))
  end
  local function refusesRoot(node, expected) refuses({ root = node, textures = {} }, expected) end

  assertFails(function() validate(3) end, 'H3 UI layout /: expected a document, got number')
  assertFails(
    function() validate(document { h3ui_layout = 2 }) end,
    'Unsupported H3 UI layout version: 2'
  )
  refuses({ extra = 1 }, 'document: unknown field extra')
  refuses({ theme = '' }, 'document/theme: expected the id of a theme')
  refuses(
    { conditions = { screen = { 1 }, textSize = {}, transparency = {} } },
    'document/conditions/screen: expected 2 numbers'
  )
  refuses({
    conditions = {
      screen = { 1, 1 },
      textSize = { header = 'big', normal = 16 },
      transparency = { chrome = 1, menu = 1 },
    },
  }, 'document/conditions/textSize: header must be a finite number')

  local white = { offset = { 0, 0 }, path = 'white', size = { 0, 0 } }
  refuses({ textures = { white, white } }, 'document/textures/1: this texture is listed twice')
  refuses(
    { textures = { white, { offset = { 1, 0 }, path = 'white', size = { 0, 0 } } } },
    'document/textures/1: nothing uses this texture'
  )
  refuses(
    { textures = { { offset = { 0, 0 }, size = { 0, 0 } } } },
    'document/textures/0: expected the path of an image'
  )
  refuses({ textures = {} }, '/props/resource: there is no texture 0')

  refusesRoot({ type = 'Window' }, '/: unknown widget type Window')
  refusesRoot({ type = 'Widget', events = {} }, '/: unknown field events')
  refusesRoot({ type = 'Widget', name = 1 }, '/: a name must be a string')
  refusesRoot(
    { type = 'Widget', element = true },
    '/: element is true or left out, and left out of the root'
  )
  refusesRoot(
    { type = 'Widget', content = { { type = 'Widget', layer = 'HUD' } } },
    '/content/0: only the root is on a layer'
  )
  refusesRoot({ type = 'Widget', props = { text = 'x' } }, '/props: unknown field text')
  refusesRoot({ type = 'Widget', props = {} }, '/props: a field with nothing in it is left out')
  refusesRoot({ type = 'Widget', content = {} }, '/content: a field with nothing in it is left out')
  refusesRoot(
    { type = 'Widget', content = { a = 1 } },
    '/content: expected a list, found the key a'
  )
  refusesRoot(
    { type = 'Widget', props = { size = { 1, 2, 3 } } },
    '/props/size: expected 2 numbers'
  )
  refusesRoot(
    { type = 'Text', props = { textColor = { 1, 1, 1, 2 } } },
    '/props/textColor: expected numbers from 0 to 1'
  )
  refusesRoot({ type = 'Text', props = { text = 4 } }, '/props/text: expected a string, got number')
  refusesRoot(
    { type = 'Widget', props = { visible = 'yes' } },
    '/props/visible: expected a boolean, got string'
  )
  refusesRoot(
    { type = 'Widget', props = { alpha = 'x' } },
    '/props/alpha: expected a finite number, got x'
  )
  refusesRoot(
    { type = 'Flex', props = { align = 'Middle' } },
    '/props/align: unknown alignment Middle'
  )
  refusesRoot(
    { type = 'Widget', interactive = { 'textChanged' } },
    '/interactive: a Widget hears no event textChanged'
  )
  refusesRoot(
    { type = 'Widget', interactive = { 'mousePress', 'focusGain' } },
    '/interactive: events are sorted, and each is listed once'
  )
  local loop = { type = 'Widget' }
  loop.content = { loop }
  refusesRoot(loop, '/content/0: this layout contains itself')
end

-- Neither format's reader guesses at a version it was not written for, older ones included.
local function testOnlyTheCurrentVersionIsRead()
  for _, version in next, { 0, 2, '1' } do
    local read, problem = pcall(H3UI.deserialize, {
      h3ui = version,
      root = { component = 'text' },
    })
    local refusal = StrFormat('Unsupported H3 UI document version: %s', version)
    assert(not read and problem:find(refusal, 1, true), problem)

    assertFails(
      function() validate { h3ui_layout = version } end,
      StrFormat('Unsupported H3 UI layout version: %s', version)
    )
  end
  assert(not pcall(H3UI.deserialize, { root = { component = 'text' } }))
end

testEncoder()
testEveryKindOfValueRoundTrips()
testWidgetTypes()
testTexturesAreListedOnce()
testTemplatesAreFlattened()
testNestedElementsAreInlined()
testCallbacksBecomeNames()
testWhatCannotBeExported()
testALayoutUsedTwiceIsWrittenTwice()
testThePublicCall()
testValidator()
testOnlyTheCurrentVersionIsRead()

print 'H3UI layout export tests passed'
