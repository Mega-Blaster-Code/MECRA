# MECRA (Modular Enet Communication and Replication Architecture)
### by: Mega-Blaster-Code

MECRA is a module designed for data communication and replication between a server and a client in a system or game with multiple users, allowing data to be automatically replicated from the server to the client.

## CORE

The CORE handles raw Lua-Enet communication by creating "routers"—abstractions of Lua-Enet channels. Each channel can contain one or more routers; the CORE receives messages from a peer and forwards them to the appropriate router. It also manages the handshake process, during which the server communicates the available channels, the routers currently in use, and the client's storage structure.

## MAIN

The MAIN component separates the server and client logic. It contains the code for both sides and sets up the host's metatable.

## STORAGE

STORAGE is the primary method for data replication between the server and the client. The server defines a base storage structure, which can include categories such as `read_only`, `public` (not visible to the client), and others. Each client has its own storage; clients cannot access each other's storage—only the server can. A "recorder" mechanism manages data replication: when requested by the server, it tracks changes made to the storage and generates a list of modifications. This list can be sent to the client, which then applies the same changes to its own local storage, ensuring that both the server and the client remain synchronized. Clients can request all changes made to their storage since the last update, or they can request a full snapshot (a complete copy) of the storage—useful if the client believes its data is out of sync and needs to rebuild its local storage.

## REPLICATION
REPLICATION not implemented
No methods/modules have been planned for REPLICATION

## SERVICE
SERVICE not implemented
Planned methods/modules, in order of priority (highest to lowest), include:
+ Commands
+ Vote Kick
+ Authentication
+ Moderation
+ Teams
+ Scoreboard
+ Object Sharing (ability to load images/sounds/models)
+ Text Chat
+ Voice Chat
+ Proximity Voice Chat



## USAGE

### server.lua
``` lua 
local mecra = require("MECRA")

local server = mecra.main.server.new("x.x.x.x") -- (ip, [, port, name])
server:open("all")

server:attach("onPlayerJoin", function(client)
    print("[SERVER] client connected:", client.address)
end)

while true do
	server:update(1/60)
end

```

### client.lua
``` lua 
local mecra = require("MECRA")

local client = mecra.main.client.new("x.x.x.x") -- (ip, [, port, name])
client:connect() -- ([ip, port])

client:attach("onPlayerJoin", function(server)
    print("[CLIENT] connected to server:", server.address)
end) -- (name, function)

while true do
	client:update(1/60) -- (dt)
end

```