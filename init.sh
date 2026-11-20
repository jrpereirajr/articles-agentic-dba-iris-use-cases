#!/bin/bash
# Script de inicialização que roda dentro do container IRIS
iris start IRIS quietly
iris session IRIS -U %SYS "Write 'Setting _SYSTEM password...', ! Set user=##class(Security.Users).%OpenId('_SYSTEM') Set user.Password='SYS' Set sc=user.%Save() Write 'Result: ', $System.Status.GetErrorText(sc), ! Set x=$System.Security.Users.UnExpireUser('_SYSTEM')"
iris stop IRIS quietly
