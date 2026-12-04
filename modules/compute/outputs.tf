output "functions" {
  description = "Mapa con nombre, ARN e invoke ARN de cada función."
  value = {
    for key, fn in aws_lambda_function.this : key => {
      name       = fn.function_name
      arn        = fn.arn
      invoke_arn = fn.invoke_arn
    }
  }
}

output "lambda_names" {
  description = "Nombres de las cinco funciones, para las alarmas y el tablero."
  value       = [for fn in aws_lambda_function.this : fn.function_name]
}
