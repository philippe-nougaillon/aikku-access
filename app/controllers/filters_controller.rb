class FiltersController < ApplicationController
  before_action :set_filter, only: %i[ show edit update destroy query]
  before_action :is_user_authorized?
  #before_action :info_notice, only: %i[index query]

  # GET /filters or /filters.json
  def index
    @filters = current_user.filters.ordered
  end

  # GET /filters/1 or /filters/1.json
  def show
  end

  # GET /filters/new
  def new
    @filter = Filter.new
    @teams = current_user.organisation.teams
  end

  # GET /filters/1/edit
  def edit
  end

  # POST /filters or /filters.json
  def create
    ensure_table_in_organisation!
    @filter = Filter.new(filter_params)
    @filter.user_id = current_user.id

    respond_to do |format|
      if @filter.save
        format.html { redirect_to query_filter_url(@filter)}
        format.json { render :show, status: :created, location: @filter }
      else
        format.html { render :new, status: :unprocessable_entity }
        format.json { render json: @filter.errors, status: :unprocessable_entity }
      end
    end
  end

  # PATCH/PUT /filters/1 or /filters/1.json
  def update
    ensure_table_in_organisation!
    respond_to do |format|
      if @filter.update(filter_params)
        format.html { redirect_to filter_url(@filter), notice: t('notice.filter.updated') }
        format.json { render :show, status: :ok, location: @filter }
      else
        format.html { render :edit, status: :unprocessable_entity }
        format.json { render json: @filter.errors, status: :unprocessable_entity }
      end
    end
  end

  # DELETE /filters/1 or /filters/1.json
  def destroy
    @filter.destroy

    respond_to do |format|
      format.html { redirect_to filters_url, notice: t('notice.filter.destroyed') }
      format.json { head :no_content }
    end
  end

  def query
    params["[query]"] ||= @filter.query
    if current_user.compte_démo? && !Rails.env.development? 
      flash[:alert] = t('notice.user.demo_not_authorized')
    else
      @filter.update(query: params["[query]"])
    end
    @records = @filter.get_filtered_records

    if params[:sort_by]
      if params[:sort_by] == session[:sort_by]
        # Si le critère de tri est le même qu'avant, basculer l'ordre
        order_by = params[:order] == 'ASC' ? 'ASC' : 'DESC'
      else
        # Si un nouveau critère de tri est choisi, trier en ordre croissant (ASC)
        order_by = 'ASC'
      end
      
      if params[:sort_by] == '0'
        @records = @filter.table.values.records_at(@records).order("\"values\".updated_at #{order_by}").pluck(:record_index).uniq
      elsif (sort_field = @filter.table.fields.find_by(id: params[:sort_by]))
        if ['Euros', 'Nombre', 'Formule'].include?(sort_field.datatype)
          @records = @filter.table.values.records_at(@records)
                          .where(field_id: sort_field.id)
                          .order(Arel.sql("CAST(data AS float) #{order_by}"))
                          .pluck(:record_index)
        else
          @records = @filter.table.values.records_at(@records)
                                  .where(field_id: sort_field.id)
                                  .order("data #{order_by}")
                                  .pluck(:record_index)
        end
      end
      
      # Mise à jour de la session pour garder la trace de l'état du tri
      session[:sort_by] = params[:sort_by]
      session[:order_by] = order_by 
    else
      # Si pas de paramètre, utiliser les valeurs par défaut (facultatif)
      session[:sort_by] ||= '0' # Par exemple, tri par '0' au début
      session[:order_by] ||= 'ASC'
    end

    respond_to do |format|
      format.html do
        @sum = Hash.new(0)
        @pagy, @records = pagy_array(@records) if @records
      end

      format.xls do
        book = CollectionToXls.new(@filter.table, @records).call
        file_contents = StringIO.new
        book.write file_contents # => Now file_contents contains the rendered file output
        filename = "Export collection d'objets '#{@filter.table.name}' du_#{Date.today.to_s}.xls"
        send_data file_contents.string.force_encoding('binary'), filename: filename 
      end
      
      format.csv do
        csv_string = CollectionToCsv.new(@filter.table, @records).call
        filename = "Export collection d'objets '#{@filter.table.name}' du_#{Date.today.to_s}.csv"
        send_data csv_string, filename: filename
      end
      format.pdf do
        pdf = ExportPdf.new
        pdf.export_collection(@filter.table, @records)
        filename = "Export_#{@filter.table.name}.pdf"
        
        send_data pdf.render, filename: filename, type: 'application/pdf'
      end
    end 
  end

  private
    # Use callbacks to share common setup or constraints between actions.
    def set_filter
      @filter = Filter.find_by(slug: params[:id])
    end

    # Only allow a list of trusted parameters through.
    def filter_params
      params.require(:filter).permit(:name, :table_id, :query)
    end

    def is_user_authorized?
      authorize @filter? @filter : Filter
    end

    def ensure_table_in_organisation!
      table_id = filter_params[:table_id]
      if table_id.present? && !current_user.organisation.tables.exists?(id: table_id)
        raise Pundit::NotAuthorizedError
      end
    end

    def info_notice
      if current_user.compte_démo? && flash[:notice] == nil && flash[:alert] == nil
        flash[:notice] = case params[:action]
        when 'index'
          t('notice.field.index')
        when 'query'
          if params.keys.count == 3 # ne pas afficher l'aide quand on applique la requête
            t('notice.filter.query')
          end
        end
      end
    end
end
