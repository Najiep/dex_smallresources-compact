DexSchemas = DexSchemas or {}

DexSchemas.status = {
    key = 'status',
    label = 'Status Core',
    description = 'Native-compatible ESX status engine for hunger, thirst and third-party statuses.',
    defaultEnabled = true,
    dependencies = {},
    fields = {
        {
            path = 'tickInterval', section = 'Runtime', label = 'Tick interval',
            description = 'How often registered status tick callbacks run.',
            type = 'integer', default = 1000, min = 250, max = 10000, step = 50, suffix = 'ms'
        },
        {
            path = 'updateInterval', section = 'Runtime', label = 'Server sync interval',
            description = 'How often the client snapshot is synchronized to xPlayer status.',
            type = 'integer', default = 30000, min = 5000, max = 300000, step = 1000, suffix = 'ms'
        },
        {
            path = 'maxStatuses', section = 'Validation', label = 'Maximum statuses',
            description = 'Maximum number of statuses accepted in one synchronization payload.',
            type = 'integer', default = 64, min = 8, max = 128, step = 1
        },
        {
            path = 'maxPayloadBytes', section = 'Validation', label = 'Maximum payload size',
            description = 'Maximum JSON payload size accepted by the server.',
            type = 'integer', default = 65536, min = 4096, max = 262144, step = 1024, suffix = 'bytes'
        },
        {
            path = 'mirrorStateBags', section = 'Compatibility', label = 'Mirror state bags',
            description = 'Mirror hunger, thirst and stress percentages to player state bags on the server.',
            type = 'boolean', default = true
        },
        {
            path = 'debug', section = 'Diagnostics', label = 'Debug logging',
            description = 'Print status lifecycle and validation messages to the console.',
            type = 'boolean', default = false
        }
    }
}
