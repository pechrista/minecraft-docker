import {
  CommandPermissionLevel,
  CustomCommandStatus,
  system,
  world,
} from "@minecraft/server";

const DATA_PROPERTY = "homes:data";
const lastLocations = new Map();

function commandPlayer(origin) {
  const player = origin.sourceEntity;
  return player?.typeId === "minecraft:player" ? player : undefined;
}

function currentLocation(player) {
  return {
    dimension: player.dimension.id,
    x: player.location.x,
    y: player.location.y,
    z: player.location.z,
  };
}

function loadData() {
  const value = world.getDynamicProperty(DATA_PROPERTY);
  if (value === undefined) {
    return { players: {} };
  }
  if (typeof value !== "string") {
    throw new Error(`${DATA_PROPERTY} is not a string`);
  }

  const data = JSON.parse(value);
  if (!data.players || typeof data.players !== "object") {
    throw new Error(`${DATA_PROPERTY} has an invalid structure`);
  }
  return data;
}

function saveData(data) {
  world.setDynamicProperty(DATA_PROPERTY, JSON.stringify(data));
}

function playerData(data, player) {
  data.players[player.id] ??= {};
  return data.players[player.id];
}

function reportError(player, operation, error) {
  console.error(`[Home Commands] ${operation} failed for ${player.name}: ${error}`);
  player.sendMessage(`§c${operation} failed. Check the server log.`);
}

function setHome(player) {
  try {
    const data = loadData();
    playerData(data, player).home = currentLocation(player);
    saveData(data);
    player.sendMessage("§aHome set.");
  } catch (error) {
    reportError(player, "Setting home", error);
  }
}

function goHome(player) {
  try {
    const data = loadData();
    const record = playerData(data, player);
    if (!record.home) {
      player.sendMessage("§eYou do not have a home set.");
      return;
    }

    record.back = currentLocation(player);
    saveData(data);
    player.teleport(record.home, {
      dimension: world.getDimension(record.home.dimension),
    });
    player.sendMessage("§aTeleported home.");
  } catch (error) {
    reportError(player, "Teleporting home", error);
  }
}

function deleteHome(player) {
  try {
    const data = loadData();
    const record = playerData(data, player);
    if (!record.home) {
      player.sendMessage("§eYou do not have a home set.");
      return;
    }

    delete record.home;
    saveData(data);
    player.sendMessage("§aHome deleted.");
  } catch (error) {
    reportError(player, "Deleting home", error);
  }
}

function goBack(player) {
  try {
    const data = loadData();
    const record = playerData(data, player);
    if (!record.back) {
      player.sendMessage("§eNo previous location is available.");
      return;
    }

    const destination = record.back;
    record.back = currentLocation(player);
    saveData(data);
    player.teleport(destination, {
      dimension: world.getDimension(destination.dimension),
    });
    player.sendMessage("§aReturned to your previous location.");
  } catch (error) {
    reportError(player, "Returning to the previous location", error);
  }
}

function registerPlayerCommand(registry, name, description, handler) {
  registry.registerCommand(
    {
      name,
      description,
      permissionLevel: CommandPermissionLevel.Any,
      cheatsRequired: false,
    },
    (origin) => {
      const player = commandPlayer(origin);
      if (!player) {
        return {
          status: CustomCommandStatus.Failure,
          message: "This command can only be used by a player.",
        };
      }

      system.run(() => handler(player));
      return { status: CustomCommandStatus.Success };
    },
  );
}

system.beforeEvents.startup.subscribe((event) => {
  const registry = event.customCommandRegistry;
  registerPlayerCommand(registry, "homes:sethome", "Set your home.", setHome);
  registerPlayerCommand(registry, "homes:home", "Teleport to your home.", goHome);
  registerPlayerCommand(registry, "homes:delhome", "Delete your home.", deleteHome);
  registerPlayerCommand(registry, "homes:back", "Return to your previous location.", goBack);
});

system.runInterval(() => {
  for (const player of world.getPlayers()) {
    lastLocations.set(player.id, currentLocation(player));
  }
}, 1);

world.afterEvents.entityDie.subscribe((event) => {
  if (event.deadEntity.typeId !== "minecraft:player") {
    return;
  }

  const location = lastLocations.get(event.deadEntity.id);
  if (!location) {
    return;
  }

  try {
    const data = loadData();
    data.players[event.deadEntity.id] ??= {};
    data.players[event.deadEntity.id].back = location;
    saveData(data);
  } catch (error) {
    console.error(`[Home Commands] Recording death location failed: ${error}`);
  }
});
