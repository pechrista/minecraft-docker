import {
  CommandPermissionLevel,
  CustomCommandParamType,
  CustomCommandStatus,
  system,
  world,
} from "@minecraft/server";
import { MAX_HOMES } from "./config.js";

const DATA_PROPERTY = "homes:data";
const DEFAULT_HOME = "home";
const HOME_NAME_PATTERN = /^[a-z0-9_-]{1,24}$/;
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
  const record = data.players[player.id];
  if (record.home && !record.homes) {
    record.homes = { [DEFAULT_HOME]: record.home };
    delete record.home;
  }
  record.homes ??= {};
  return record;
}

function reportError(player, operation, error) {
  console.error(`[Home Commands] ${operation} failed for ${player.name}: ${error}`);
  player.sendMessage(`§c${operation} failed. Check the server log.`);
}

function homeName(value) {
  const name = (value ?? DEFAULT_HOME).toLowerCase();
  return HOME_NAME_PATTERN.test(name) ? name : undefined;
}

function homeList(record) {
  return Object.keys(record.homes).sort();
}

function setHome(player, requestedName) {
  try {
    const name = homeName(requestedName);
    if (!name) {
      player.sendMessage("§cHome names must be 1-24 characters using letters, numbers, _ or -.");
      return;
    }

    const data = loadData();
    const record = playerData(data, player);
    if (!record.homes[name] && homeList(record).length >= MAX_HOMES) {
      player.sendMessage(`§cYou have reached the limit of ${MAX_HOMES} homes.`);
      return;
    }

    record.homes[name] = currentLocation(player);
    saveData(data);
    player.sendMessage(`§aHome '${name}' set.`);
  } catch (error) {
    reportError(player, "Setting home", error);
  }
}

function goHome(player, requestedName) {
  try {
    const name = homeName(requestedName);
    if (!name) {
      player.sendMessage("§cInvalid home name.");
      return;
    }

    const data = loadData();
    const record = playerData(data, player);
    const destination = record.homes[name];
    if (!destination) {
      player.sendMessage(`§eHome '${name}' does not exist.`);
      return;
    }

    record.back = currentLocation(player);
    saveData(data);
    player.teleport(destination, {
      dimension: world.getDimension(destination.dimension),
    });
    player.sendMessage(`§aTeleported to home '${name}'.`);
  } catch (error) {
    reportError(player, "Teleporting home", error);
  }
}

function deleteHome(player, requestedName) {
  try {
    const name = homeName(requestedName);
    if (!name) {
      player.sendMessage("§cInvalid home name.");
      return;
    }

    const data = loadData();
    const record = playerData(data, player);
    if (!record.homes[name]) {
      player.sendMessage(`§eHome '${name}' does not exist.`);
      return;
    }

    delete record.homes[name];
    saveData(data);
    player.sendMessage(`§aHome '${name}' deleted.`);
  } catch (error) {
    reportError(player, "Deleting home", error);
  }
}

function listHomes(player) {
  try {
    const data = loadData();
    const homes = homeList(playerData(data, player));
    if (homes.length === 0) {
      player.sendMessage("§eYou do not have any homes set.");
      return;
    }

    player.sendMessage(`§aHomes (${homes.length}/${MAX_HOMES}): §f${homes.join(", ")}`);
  } catch (error) {
    reportError(player, "Listing homes", error);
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

function registerPlayerCommand(registry, name, description, handler, acceptsHomeName = false) {
  registry.registerCommand(
    {
      name,
      description,
      permissionLevel: CommandPermissionLevel.Any,
      cheatsRequired: false,
      optionalParameters: acceptsHomeName
        ? [{ type: CustomCommandParamType.String, name: "homeName" }]
        : undefined,
    },
    (origin, requestedName) => {
      const player = commandPlayer(origin);
      if (!player) {
        return {
          status: CustomCommandStatus.Failure,
          message: "This command can only be used by a player.",
        };
      }

      system.run(() => handler(player, requestedName));
      return { status: CustomCommandStatus.Success };
    },
  );
}

system.beforeEvents.startup.subscribe((event) => {
  const registry = event.customCommandRegistry;
  registerPlayerCommand(registry, "homes:sethome", "Set a named home.", setHome, true);
  registerPlayerCommand(registry, "homes:home", "Teleport to a named home.", goHome, true);
  registerPlayerCommand(registry, "homes:delhome", "Delete a named home.", deleteHome, true);
  registerPlayerCommand(registry, "homes:listhomes", "List your homes.", listHomes);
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
