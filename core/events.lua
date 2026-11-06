local Events = {}
Events.__index = Events

function Events.new()
  local self = setmetatable({}, Events)
  self.listeners = {}
  return self
end

function Events:on(eventName, fn, priority)
  if not self.listeners[eventName] then
    self.listeners[eventName] = {}
  end
  table.insert(self.listeners[eventName], {
    fn = fn,
    priority = priority or 0
  })
  table.sort(self.listeners[eventName], function(a, b)
    return a.priority > b.priority
  end)
end

function Events:emit(eventName, ...)
  local list = self.listeners[eventName]
  if not list then return end
  for _, item in ipairs(list) do
    local stop = item.fn(...)
    if stop == true then
      break
    end
  end
end

function Events:clear()
  self.listeners = {}
end

return Events
