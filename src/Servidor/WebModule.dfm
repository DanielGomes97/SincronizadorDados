object WebModule1: TWebModule1
  Actions = <
    item
      Default = True
      Name = 'DefaultHandler'
      PathInfo = '/'
      OnAction = WebModule1DefaultHandlerAction
    end
    item
      Name = 'Consultar'
      PathInfo = '/Consulta/Produtos'
      OnAction = WebModule1ConsultarAction
    end
    item
      Name = 'DownloadZip'
      PathInfo = '/Download/zip'
      OnAction = WebModule1DownloadZipAction
    end
    item
      Name = 'DownloadLoteZip'
      PathInfo = '/Download/lote/zip'
      OnAction = WebModule1DownloadLotAction
    end
    item
      MethodType = mtPost
      Name = 'SincronizarLogs'
      PathInfo = '/Sincronizar/Logs'
      OnAction = WebModule1PingAction
    end
    item
      Name = 'SincronizarEstrutura'
      PathInfo = '/sincronizar/estrutura'
      OnAction = WebModule1SincronizarEstruturaAction
    end>
  Height = 230
  Width = 415
end
