-- =============================================================================
-- CONFIGURATION & REAL SYSTEM DETECT (Termux Native)
-- =============================================================================
-- Безопасное получение данных из системы с закрытием дескрипторов
local function get_system_output(cmd, default)
    local handle = io.popen(cmd .. " 2>/dev/null")
    if not handle then return default end
    local result = handle:read("*l")
    handle:close()
    return result and result ~= "" and result or default
end

local real_user = get_system_output("whoami", "termux")
local real_host = get_system_output("uname -n", "localhost")

local CONFIG = {
    HOSTNAME    = real_host,
    USER        = real_user,
    PROMPT_CHAR = real_user == "root" and "#" or "$",
    VERSION     = "1.0.0"
}

local COLORS = {
    TEXT     = "\27[37m",
    LOGO     = "\27[1;36m", -- Жирный бирюзовый
    USER     = "\27[1;32m", -- Жирный зеленый
    PATH     = "\27[1;34m", -- Жирный синий
    RESET    = "\27[0m",
    ALERT    = "\27[1;31m", -- Красный для ошибок
    SUCCESS  = "\27[1;33m"  -- Желтый/Золотой для системных уведомлений
}

local logo = [[
    _     ____               _              _   
   / \   |  _ \ _ __ ___    (_)  ___   ___ | |_ 
  / _ \  | |_) | '__/ _ \   | | / _ \ / __|| __|
 / ___ \ |  __/| | | (_) |  | ||  __/| (__ | |_ 
/_/   \_\|_|   |_|  \___/  _/ | \___| \___| \__|
                          |__/                   
]]

-- =============================================================================
-- KERNEL / CORE FUNCTIONS
-- =============================================================================
local OS = {
    running = true,
    current_path = "",
    cached_width = 80
}

-- Инициализация реального пути
OS.current_path = os.getenv("PWD") or get_system_output("pwd", "~")

-- Быстрая и плавная очистка экрана в Termux
function OS.clear_screen()
    io.write("\27[2J\27[H")
end

-- Оптимизированное получение ширины экрана (с кэшированием)
function OS.get_terminal_width()
    local cols = os.getenv("COLUMNS")
    if cols and tonumber(cols) then
        OS.cached_width = tonumber(cols)
        return OS.cached_width
    end
    
    local handle = io.popen("tput cols 2>/dev/null")
    if handle then
        local result = handle:read("*a")
        handle:close()
        if result then
            OS.cached_width = tonumber(result:match("(%d+)")) or OS.cached_width
        end
    end
    return OS.cached_width
end

-- Красивый вывод логотипа по центру
function OS.show_logo()
    local term_width = OS.get_terminal_width()
    for line in logo:gmatch("[^\r\n]+") do
        local padding = math.max(0, math.floor((term_width - #line) / 2))
        print(string.rep(" ", padding) .. COLORS.LOGO .. line .. COLORS.RESET)
    end
    print(string.rep("—", term_width))
    print(string.format(" Добро пожаловать в Apropos OS v%s! Наберите 'help' для списка команд.", CONFIG.VERSION))
    print(string.format(" Режим: %s. Для вызова системных команд используйте: run <команда>", CONFIG.USER == "root" and "Администратор" or "Пользователь"))
    print(string.rep("—", term_width) .. "\n")
end

-- Сокращение пути для красивого вывода (заменяет домашнюю папку на ~)
local function get_pretty_path()
    local home = os.getenv("HOME") or ""
    if home ~= "" and OS.current_path:sub(1, #home) == home then
        return "~" .. OS.current_path:sub(#home + 1)
    end
    return OS.current_path
end

-- Отрисовка приглашения командной строки (Prompt)
function OS.get_prompt()
    return string.format("%s%s@%s%s:%s%s%s%s%s ", 
        COLORS.USER, CONFIG.USER, CONFIG.HOSTNAME, COLORS.RESET,
        COLORS.PATH, get_pretty_path(), COLORS.RESET,
        CONFIG.PROMPT_CHAR, COLORS.RESET
    )
end

-- =============================================================================
-- SYSTEM COMMANDS REGISTRY
-- =============================================================================
local commands = {}

commands["help"] = {
    desc = "Показать список доступных команд",
    action = function()
        print("\nВстроенные команды:")
        -- Сортировка команд по алфавиту для красоты
        local sorted_names = {}
        for name in pairs(commands) do table.insert(sorted_names, name) end
        table.sort(sorted_names)
        
        for _, name in ipairs(sorted_names) do
            print(string.format("  %-10s — %s", name, commands[name].desc))
        end
        print()
    end
}

commands["clear"] = {
    desc = "Очистить экран терминала",
    action = function()
        OS.clear_screen()
        OS.show_logo()
    end
}

commands["about"] = {
    desc = "Информация о системе",
    action = function()
        print(string.format("\nПсевдо-ОС 'Apropos' для Termux\nВерсия: %s\nЯдро среды: Lua %s\nПлатформа: %s\n", 
            CONFIG.VERSION, _VERSION, CONFIG.HOSTNAME))
    end
}

commands["whoami"] = {
    desc = "Показать текущего пользователя",
    action = function()
        print(CONFIG.USER)
    end
}

commands["exit"] = {
    desc = "Завершить работу псевдо-ОС",
    action = function()
        print(COLORS.ALERT .. "Завершение работы системы... До свидания!" .. COLORS.RESET)
        OS.running = false
    end
}

commands["cd"] = {
    desc = "Изменить текущую директорию (реально)",
    action = function(args)
        local target = args[1] or os.getenv("HOME") or "."
        -- Пытаемся сменить директорию в самом процессе Lua
        local success = os.execute("cd " .. string.format("%q", target))
        if success then
            -- Получаем абсолютный путь после перехода
            OS.current_path = get_system_output("cd " .. string.format("%q", target) .. " && pwd", OS.current_path)
        else
            print(COLORS.ALERT .. "Ошибка: Не удалось перейти в директорию " .. target .. COLORS.RESET)
        end
    end
}

commands["ls"] = {
    desc = "Показать файлы в текущей директории (реально)",
    action = function()
        -- Запускаем встроенный ls с поддержкой цвета
        os.execute("ls --color=auto -CF " .. string.format("%q", OS.current_path))
    end
}

commands["run"] = {
    desc = "Выполнить реальную команду в Termux (Пример: run ls -la)",
    action = function(args, raw_string)
        if not raw_string or raw_string == "" then
            print(COLORS.ALERT .. "Ошибка: Укажите команду для выполнения. Пример: run uname -a" .. COLORS.RESET)
            return
        end
        print(COLORS.SUCCESS .. "[Запуск системной команды: " .. raw_string .. "]" .. COLORS.RESET)
        -- Выполняем в контексте текущей директории псевдо-ОС
        os.execute("cd " .. string.format("%q", OS.current_path) .. " && " .. raw_string)
        print()
    end
}

-- =============================================================================
-- MAIN LOOP (Жизненный цикл ОС)
-- =============================================================================
function OS.init()
    OS.clear_screen()
    OS.show_logo()
    
    while OS.running do
        io.write(OS.get_prompt())
        local input = io.read()
        
        if input then
            input = input:match("^%s*(.-)%s*$") -- Тримминг
            if input ~= "" then
                local cmd_name, rest_of_input = input:match("^(%S+)%s*(.*)$")
                rest_of_input = rest_of_input or ""
                
                if commands[cmd_name] then
                    local args = {}
                    for w in rest_of_input:gmatch("%S+") do
                        table.insert(args, w)
                    end
                    commands[cmd_name].action(args, rest_of_input)
                else
                    print(string.format("%sКоманда не найдена: %s%s", COLORS.ALERT, cmd_name, COLORS.RESET))
                end
            end
        else
            -- Обработка Ctrl+D (EOF)
            print() -- Перенос строки для красивого выхода
            commands["exit"].action()
        end
    end
end

-- Запуск системы
OS.init()
